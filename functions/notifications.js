const crypto = require('node:crypto');
const {
  FieldValue,
  Timestamp,
  getFirestore,
} = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const {
  onDocumentCreated,
  onDocumentWritten,
} = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');

const db = getFirestore();
const messaging = getMessaging();
const REGION = 'us-central1';
const DEFAULT_TIMEZONE = 'America/Managua';
const SUPPORTED_TIMEZONES = new Set([
  'America/Managua',
  'America/Costa_Rica',
  'America/Guatemala',
  'America/Honduras',
  'America/El_Salvador',
  'America/Panama',
  'America/Mexico_City',
  'America/Bogota',
  'America/Lima',
  'America/Santiago',
  'America/Argentina/Buenos_Aires',
  'America/New_York',
  'UTC',
]);
const MAX_DAILY_LIMIT = 20;
const MAX_ATTEMPTS = 5;
const LEASE_MS = 2 * 60 * 1000;
const MAX_JOBS_PER_RUN = 50;
const WELLNESS_COOLDOWN_MS = 24 * 60 * 60 * 1000;
const RECENT_ACTIVITY_MS = 4 * 60 * 60 * 1000;
const EMOTIONAL_WINDOW_MS = 48 * 60 * 60 * 1000;
// Timeout para confirmacion de entrega: 30 minutos
const DELIVERY_TIMEOUT_MINUTES = 30;

const notificationCopy = {
  mood_reminder: {
    title: 'Un momento para ti',
    body: '¿Cómo te sientes hoy? Puedes registrar tu estado cuando quieras.',
  },
  mission_reminder: {
    title: 'Tu misión de hoy te espera',
    body: 'Tienes una actividad pendiente. Puedes retomarla cuando quieras.',
  },
  wellness_recommendation: {
    title: 'Un momento para cuidarte',
    body: 'Prueba una pausa breve de respiración o una actividad de bienestar.',
  },
};

const reschedulableSkipReasons = new Set([
  'preferences_changed',
  'timezone_changed',
  'schedule_changed',
  'user_inactive',
]);

// Estados validos para notification_jobs
const VALID_JOB_STATUSES = new Set([
  'scheduled',
  'accepted',
  'delivered',
  'displayed',
  'retryable',
  'processing',
  'skipped',
  'failed',
  'delivery_timeout',
  'delivery_failed',
]);

const CLIENT_FAILURE_REASON_CODES = new Set([
  'local_display_failed',
]);

function preferencesReference(uid) {
  return db
    .collection('users')
    .doc(uid)
    .collection('notification_preferences')
    .doc('settings');
}

function userReference(uid) {
  return db.collection('users').doc(uid);
}

function validTimezone(value) {
  if (typeof value !== 'string' || !SUPPORTED_TIMEZONES.has(value)) {
    return DEFAULT_TIMEZONE;
  }
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: value }).format(new Date());
    return value;
  } catch (_) {
    console.warn(`Zona horaria no válida; se usará ${DEFAULT_TIMEZONE}.`);
    return DEFAULT_TIMEZONE;
  }
}

function zonedParts(instant, timezone) {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone: timezone,
    calendar: 'gregory',
    numberingSystem: 'latn',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(instant);
  const values = Object.fromEntries(parts.map((part) => [part.type, part.value]));
  return {
    year: Number(values.year),
    month: Number(values.month),
    day: Number(values.day),
    hour: Number(values.hour) % 24,
    minute: Number(values.minute),
    second: Number(values.second),
  };
}

function dateKeyFromParts(parts) {
  return `${String(parts.year).padStart(4, '0')}-${String(parts.month).padStart(2, '0')}-${String(parts.day).padStart(2, '0')}`;
}

function localDateKey(instant, timezone) {
  return dateKeyFromParts(zonedParts(instant, validTimezone(timezone)));
}

function parseDateKey(dateKey) {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateKey);
  if (!match) throw new Error(`Fecha local no válida: ${dateKey}`);
  return { year: Number(match[1]), month: Number(match[2]), day: Number(match[3]) };
}

function addDays(dateKey, count) {
  const { year, month, day } = parseDateKey(dateKey);
  const value = new Date(Date.UTC(year, month - 1, day + count));
  return dateKeyFromParts({
    year: value.getUTCFullYear(),
    month: value.getUTCMonth() + 1,
    day: value.getUTCDate(),
  });
}

function parseTime(time) {
  const match = /^(\d{2}):(\d{2})$/.exec(String(time || ''));
  if (!match) return { hour: 8, minute: 0 };
  const hour = Number(match[1]);
  const minute = Number(match[2]);
  if (hour > 23 || minute > 59) return { hour: 8, minute: 0 };
  return { hour, minute };
}

function wallTimeToUtc(dateKey, time, timezone) {
  const zone = validTimezone(timezone);
  const { year, month, day } = parseDateKey(dateKey);
  const { hour, minute } = parseTime(time);
  const targetWallClock = Date.UTC(year, month - 1, day, hour, minute);
  let candidate = new Date(targetWallClock);

  // Iteratively correct the UTC guess using the wall-clock offset in this zone.
  for (let attempt = 0; attempt < 6; attempt += 1) {
    const local = zonedParts(candidate, zone);
    const representedWallClock = Date.UTC(
      local.year,
      local.month - 1,
      local.day,
      local.hour,
      local.minute,
    );
    const difference = representedWallClock - targetWallClock;
    if (difference === 0) return candidate;
    candidate = new Date(candidate.getTime() - difference);
  }

  // A daylight-saving gap can make a wall time nonexistent. Move to the
  // nearest valid local minute after the requested time.
  const center = candidate.getTime();
  let nearest = null;
  for (let offset = -180; offset <= 180; offset += 1) {
    const instant = new Date(center + offset * 60 * 1000);
    const local = zonedParts(instant, zone);
    const representedWallClock = Date.UTC(
      local.year,
      local.month - 1,
      local.day,
      local.hour,
      local.minute,
    );
    const difference = representedWallClock - targetWallClock;
    if (difference < 0) continue;
    if (
      nearest === null ||
      difference < nearest.difference ||
      (difference === nearest.difference && instant < nearest.instant)
    ) {
      nearest = { instant, difference };
    }
  }
  return nearest?.instant || candidate;
}

function minutesOfDay(time) {
  const parsed = parseTime(time);
  return parsed.hour * 60 + parsed.minute;
}

function isInQuietHours(time, preferences) {
  if (preferences.quietHoursEnabled !== true) return false;
  const start = minutesOfDay(preferences.quietHoursStart);
  const end = minutesOfDay(preferences.quietHoursEnd);
  if (start === end) return false;
  const current = minutesOfDay(time);
  if (start < end) return current >= start && current < end;
  return current >= start || current < end;
}

function scheduleOutsideQuietHours(dateKey, time, preferences) {
  if (!isInQuietHours(time, preferences)) return { dateKey, time };

  const start = minutesOfDay(preferences.quietHoursStart);
  const end = minutesOfDay(preferences.quietHoursEnd);
  const current = minutesOfDay(time);
  const quietCrossesMidnight = start > end;
  const nextDate = quietCrossesMidnight && current >= start
    ? addDays(dateKey, 1)
    : dateKey;
  return {
    dateKey: nextDate,
    time: preferences.quietHoursEnd,
  };
}

function idempotencyKey(uid, localDate, slot) {
  return crypto
    .createHash('sha256')
    .update(`${uid}|daily_prompt|${localDate}|${slot}`)
    .digest('hex');
}

function getFirestoreDate(value) {
  if (value instanceof Timestamp) return value.toDate();
  if (value instanceof Date) return value;
  if (typeof value === 'string') {
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
  }
  return null;
}

function activityMinutes(dates, timezone) {
  return dates
    .filter((date) => date instanceof Date && !Number.isNaN(date.getTime()))
    .map((date) => {
      const local = zonedParts(date, timezone);
      return local.hour * 60 + local.minute;
    })
    .sort((left, right) => left - right);
}

function adaptiveTime(samples, fallback, minimum, maximum) {
  if (samples.length < 3) return fallback;
  const middle = Math.floor(samples.length / 2);
  const median = samples.length % 2 === 0
    ? Math.round((samples[middle - 1] + samples[middle]) / 2)
    : samples[middle];
  const bounded = Math.max(minimum, Math.min(maximum, median));
  const rounded = Math.round(bounded / 15) * 15;
  const value = Math.max(minimum, Math.min(maximum, rounded));
  return `${String(Math.floor(value / 60)).padStart(2, '0')}:${String(value % 60).padStart(2, '0')}`;
}

async function getAdaptiveTimes(uid, preferences, timezone, now) {
  if (preferences.scheduleMode !== 'adaptive') {
    return {
      morningTime: preferences.morningTime || '08:00',
      afternoonTime: preferences.afternoonTime || '15:00',
    };
  }

  const cutoff = Timestamp.fromDate(new Date(now.getTime() - 14 * 24 * 60 * 60 * 1000));
  const moodQuery = db
    .collection('moods')
    .doc(uid)
    .collection('moods')
    .where('createdAt', '>=', cutoff)
    .orderBy('createdAt', 'desc')
    .limit(30)
    .select('createdAt');
  const missionQuery = db
    .collection('user_regulation_missions')
    .doc(uid)
    .collection('dates')
    .orderBy('date', 'desc')
    .limit(14);
  const [moods, missions] = await Promise.all([moodQuery.get(), missionQuery.get()]);

  const moodDates = moods.docs
    .map((document) => getFirestoreDate(document.get('createdAt')))
    .filter((date) => date && date.getTime() >= now.getTime() - 14 * 24 * 60 * 60 * 1000);
  const missionDates = [];
  for (const document of missions.docs) {
    const items = document.get('items');
    if (!Array.isArray(items)) continue;
    for (const item of items) {
      if (item?.isCompleted !== true) continue;
      const completedAt = getFirestoreDate(item.completedAt);
      if (completedAt && completedAt.getTime() >= now.getTime() - 14 * 24 * 60 * 60 * 1000) {
        missionDates.push(completedAt);
      }
    }
  }

  const morningSamples = activityMinutes(moodDates, timezone);
  const afternoonSamples = activityMinutes(missionDates, timezone);
  return {
    morningTime: adaptiveTime(morningSamples, preferences.morningTime || '08:00', 7 * 60, 11 * 60 + 45),
    afternoonTime: adaptiveTime(afternoonSamples, preferences.afternoonTime || '15:00', 13 * 60, 20 * 60),
  };
}

async function createOrRefreshJob({ uid, localDate, slot, timezone, scheduledAt }) {
  const key = idempotencyKey(uid, localDate, slot);
  const reference = db.collection('notification_jobs').doc(key);
  const nowTimestamp = Timestamp.now();

  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reference);
    const job = snapshot.data();
    const nextJob = {
      uid,
      slot,
      localDate,
      timezone,
      scheduledAt: Timestamp.fromDate(scheduledAt),
      status: 'scheduled',
      reasonCode: null,
      updatedAt: nowTimestamp,
      // Campos para tracking de entrega real
      sentAt: null,
      deviceReceivedAt: null,
      displayedAt: null,
      failedAt: null,
      failureReason: null,
    };

    if (!snapshot.exists) {
      transaction.create(reference, {
        ...nextJob,
        attempts: 0,
        reserved: false,
        createdAt: nowTimestamp,
      });
      return;
    }

    const mayRearm = job.status === 'scheduled' ||
      job.status === 'retryable' ||
      (job.status === 'skipped' && reschedulableSkipReasons.has(job.reasonCode));
    if (!mayRearm) return;

    const sameSchedule = job.scheduledAt instanceof Timestamp &&
      job.scheduledAt.toMillis() === scheduledAt.getTime() &&
      job.timezone === timezone &&
      job.localDate === localDate &&
      job.status === 'scheduled';
    if (sameSchedule) return;
    transaction.set(reference, nextJob, { merge: true });
  });
}

async function skipPastJob({ uid, localDate, slot }) {
  const reference = db.collection('notification_jobs').doc(idempotencyKey(uid, localDate, slot));
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reference);
    if (!snapshot.exists || snapshot.get('status') !== 'scheduled') return;
    transaction.update(reference, {
      status: 'skipped',
      reasonCode: 'past_slot',
      reserved: false,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

async function planUserNotifications(uid, preferencesOverride = null, now = new Date()) {
  const preferenceSnapshot = preferencesOverride
    ? null
    : await preferencesReference(uid).get();
  const preferences = preferencesOverride || preferenceSnapshot?.data();
  if (!preferences || preferences.enabled !== true) return;

  const dailyLimit = Number(preferences.maxNotificationsPerDay);
  if (!Number.isFinite(dailyLimit) || dailyLimit <= 0) return;

  const timezone = validTimezone(preferences.timezone);
  const times = await getAdaptiveTimes(uid, preferences, timezone, now);
  const localToday = localDateKey(now, timezone);
  const slots = [
    { name: 'morning', time: times.morningTime },
    { name: 'afternoon', time: times.afternoonTime },
  ];

  for (const offset of [0, 1]) {
    const requestedDate = addDays(localToday, offset);
    for (const slot of slots) {
      const adjusted = scheduleOutsideQuietHours(requestedDate, slot.time, preferences);
      const scheduledAt = wallTimeToUtc(adjusted.dateKey, adjusted.time, timezone);
      if (scheduledAt.getTime() <= now.getTime()) {
        await skipPastJob({
          uid,
          localDate: adjusted.dateKey,
          slot: slot.name,
        });
        continue;
      }
      await createOrRefreshJob({
        uid,
        localDate: adjusted.dateKey,
        slot: slot.name,
        timezone,
        scheduledAt,
      });
    }
  }
}

async function cancelPendingJobs(uid) {
  const snapshot = await db
    .collection('notification_jobs')
    .where('uid', '==', uid)
    .where('status', 'in', ['scheduled', 'retryable'])
    .get();

  for (let start = 0; start < snapshot.docs.length; start += 450) {
    const batch = db.batch();
    for (const document of snapshot.docs.slice(start, start + 450)) {
      batch.update(document.ref, {
        status: 'skipped',
        reasonCode: 'preferences_changed',
        reserved: false,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}

function changedSchedulingPreferences(before, after) {
  const fields = [
    'enabled',
    'moodReminders',
    'missionReminders',
    'wellnessRecommendations',
    'scheduleMode',
    'morningTime',
    'afternoonTime',
    'timezone',
    'quietHoursEnabled',
    'quietHoursStart',
    'quietHoursEnd',
    'maxNotificationsPerDay',
  ];
  return fields.some((field) => before?.[field] !== after?.[field]);
}

async function refreshPlanForUser(uid) {
  const snapshot = await preferencesReference(uid).get();
  const preferences = snapshot.data();
  if (!preferences || preferences.enabled !== true) return;
  await planUserNotifications(uid, preferences);
}

function withinQuietHoursNow(now, preferences, timezone) {
  const local = zonedParts(now, timezone);
  const time = `${String(local.hour).padStart(2, '0')}:${String(local.minute).padStart(2, '0')}`;
  return isInQuietHours(time, preferences);
}

function latestMoodShowsNeedForWellness(moodDocuments) {
  const negativeEmotions = new Set(['ansioso', 'estresado', 'triste']);
  let elevatedCount = 0;
  for (const document of moodDocuments.slice(0, 3)) {
    const emotion = String(document.get('emotion') || '').trim().toLowerCase();
    const intensity = Number(document.get('intensity'));
    if (negativeEmotions.has(emotion) && Number.isFinite(intensity) && intensity >= 7) {
      elevatedCount += 1;
    }
  }
  return elevatedCount >= 2;
}

function recentMissionCompletion(items, now) {
  return items.some((item) => {
    if (item?.isCompleted !== true) return false;
    const completedAt = getFirestoreDate(item.completedAt);
    return completedAt && now.getTime() - completedAt.getTime() <= RECENT_ACTIVITY_MS &&
      completedAt.getTime() <= now.getTime();
  });
}

function selectNotificationType({
  job,
  preferences,
  timezone,
  now,
  moodDocuments,
  missionData,
  stateData,
}) {
  const today = localDateKey(now, timezone);
  const moodToday = moodDocuments.some((document) => {
    const createdAt = getFirestoreDate(document.get('createdAt'));
    return createdAt && localDateKey(createdAt, timezone) === today;
  });
  const missionItems = Array.isArray(missionData?.items) ? missionData.items : [];
  const hasPendingMission = missionItems.some((item) => item?.isCompleted !== true);

  const lastWellness = getFirestoreDate(stateData?.lastWellnessSentAt);
  const wellnessCooldownPassed = !lastWellness ||
    now.getTime() - lastWellness.getTime() >= WELLNESS_COOLDOWN_MS;
  const wellnessSignal = preferences.wellnessRecommendations === true &&
    wellnessCooldownPassed &&
    latestMoodShowsNeedForWellness(moodDocuments);

  if (preferences.scheduleMode !== 'fixed') {
    const recentMood = moodDocuments.some((document) => {
      const createdAt = getFirestoreDate(document.get('createdAt'));
      return createdAt && now.getTime() - createdAt.getTime() <= RECENT_ACTIVITY_MS &&
        createdAt.getTime() <= now.getTime();
    });
    if (recentMood || recentMissionCompletion(missionItems, now)) {
      return { type: null, reasonCode: 'recent_activity' };
    }
  }

  if (job.slot === 'morning') {
    if (wellnessSignal) return { type: 'wellness_recommendation' };
    if (preferences.moodReminders === true && !moodToday) {
      return { type: 'mood_reminder' };
    }
    return { type: null, reasonCode: moodToday ? 'mood_already_recorded' : 'no_eligible_category' };
  }

  if (preferences.missionReminders === true && hasPendingMission) {
    return { type: 'mission_reminder' };
  }
  if (wellnessSignal) return { type: 'wellness_recommendation' };
  if (preferences.moodReminders === true && !moodToday) {
    return { type: 'mood_reminder' };
  }
  return {
    type: null,
    reasonCode: hasPendingMission ? 'mission_reminder_disabled' : 'no_eligible_category',
  };
}

function normalizeDailyLimit(value) {
  const numeric = Number(value);
  if (!Number.isFinite(numeric)) return 0;
  return Math.max(0, Math.min(MAX_DAILY_LIMIT, Math.floor(numeric)));
}

async function claimJob(jobReference) {
  return db.runTransaction(async (transaction) => {
    const jobSnapshot = await transaction.get(jobReference);
    if (!jobSnapshot.exists) return { claimed: false };
    const job = jobSnapshot.data();
    const now = new Date();
    const existingLease = getFirestoreDate(job.leaseUntil);
    if (job.status === 'processing' && existingLease && existingLease.getTime() > now.getTime()) {
      return { claimed: false };
    }
    if (!['scheduled', 'retryable', 'processing'].includes(job.status)) {
      return { claimed: false };
    }
    const scheduledAt = getFirestoreDate(job.scheduledAt);
    if (scheduledAt && scheduledAt.getTime() > now.getTime()) return { claimed: false };

    const uid = job.uid;
    const prefRef = preferencesReference(uid);
    const profileRef = userReference(uid);
    const counterRef = db.collection('notification_daily_counters').doc(`${uid}_${job.localDate}`);
    const stateRef = db.collection('user_notification_state').doc(uid);
    const zone = validTimezone(job.timezone);
    const moodRef = db.collection('moods').doc(uid).collection('moods');
    const localCutoff = Timestamp.fromDate(new Date(now.getTime() - EMOTIONAL_WINDOW_MS));
    const moodQuery = moodRef
      .where('createdAt', '>=', localCutoff)
      .orderBy('createdAt', 'desc')
      .limit(3)
      .select('createdAt', 'emotion', 'intensity');
    const today = localDateKey(now, zone);
    const missionRef = db
      .collection('user_regulation_missions')
      .doc(uid)
      .collection('dates')
      .doc(today);
    const deviceQuery = userReference(uid)
      .collection('devices')
      .where('enabled', '==', true)
      .select('fcmToken');

    const [profileSnapshot, prefSnapshot, counterSnapshot, stateSnapshot, moods, missionSnapshot, devices] = await Promise.all([
      transaction.get(profileRef),
      transaction.get(prefRef),
      transaction.get(counterRef),
      transaction.get(stateRef),
      transaction.get(moodQuery),
      transaction.get(missionRef),
      transaction.get(deviceQuery),
    ]);
    const preferences = prefSnapshot.data();
    const counter = counterSnapshot.data() || { reservedCount: 0, sentCount: 0, categories: {} };
    const state = stateSnapshot.data() || {};

    const releasePriorReservation = () => {
      if (job.reserved !== true) return;
      transaction.set(counterRef, {
        ...counter,
        reservedCount: Math.max(0, Number(counter.reservedCount || 0) - 1),
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    };
    const skip = (reasonCode) => {
      releasePriorReservation();
      transaction.update(jobReference, {
        status: 'skipped',
        reasonCode,
        reserved: false,
        leaseUntil: FieldValue.delete(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      return { claimed: false, reasonCode };
    };

    if (!profileSnapshot.exists || profileSnapshot.get('status') !== 'active') {
      return skip('user_inactive');
    }
    if (!preferences || preferences.enabled !== true) return skip('preferences_disabled');
    const preferenceTimezone = validTimezone(preferences.timezone);
    if (preferenceTimezone !== zone) return skip('timezone_changed');
    if (today !== job.localDate) return skip('local_date_expired');

    if (withinQuietHoursNow(now, preferences, zone)) {
      return skip('quiet_hours');
    }

    const moodDocuments = moods.docs;
    const missionData = missionSnapshot.data();
    const decision = selectNotificationType({
      job,
      preferences,
      timezone: zone,
      now,
      moodDocuments,
      missionData,
      stateData: state,
    });
    if (!decision.type) return skip(decision.reasonCode || 'no_eligible_category');

    const activeTokens = [...new Set(devices.docs
      .map((document) => document.get('fcmToken'))
      .filter((token) => typeof token === 'string' && token.trim().length > 0))];
    if (activeTokens.length === 0) return skip('no_active_devices');

    const dailyLimit = normalizeDailyLimit(preferences.maxNotificationsPerDay);
    const reservedCount = Math.max(0, Number(counter.reservedCount || 0));
    const sentCount = Math.max(0, Number(counter.sentCount || 0));
    if (dailyLimit === 0 || (job.reserved !== true && sentCount + reservedCount >= dailyLimit)) {
      return skip('daily_limit_reached');
    }

    if (job.reserved !== true) {
      transaction.set(counterRef, {
        uid,
        localDate: job.localDate,
        reservedCount: reservedCount + 1,
        sentCount,
        categories: counter.categories || {},
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    }

    const attempts = Number(job.attempts || 0) + 1;
    transaction.update(jobReference, {
      status: 'processing',
      notificationType: decision.type,
      reasonCode: null,
      reserved: true,
      attempts,
      leaseUntil: Timestamp.fromDate(new Date(now.getTime() + LEASE_MS)),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return {
      claimed: true,
      uid,
      localDate: job.localDate,
      timezone: zone,
      notificationType: decision.type,
      tokens: activeTokens,
      attempts,
      counterPath: counterRef.path,
      statePath: stateRef.path,
      jobId: jobReference.id,
    };
  });
}

function isInvalidTokenError(code) {
  return code === 'messaging/invalid-registration-token' ||
    code === 'messaging/registration-token-not-registered';
}

async function sendNotification(claim) {
  const copy = notificationCopy[claim.notificationType];
  if (!copy) throw new Error('notification_type_not_supported');
  let successes = 0;
  let retryableFailures = 0;
  const invalidTokens = [];
  const tokenChunks = [];
  for (let start = 0; start < claim.tokens.length; start += 500) {
    tokenChunks.push(claim.tokens.slice(start, start + 500));
  }

  for (const tokens of tokenChunks) {
    const response = await messaging.sendEachForMulticast({
      tokens,
      notification: copy,
      data: {
        type: claim.notificationType,
        notificationId: claim.jobId,
      },
      android: {
        priority: 'high',
        notification: { tag: claim.jobId.slice(0, 32) },
      },
      apns: {
        payload: {
          aps: {
            'content-available': 1,
          },
        },
      },
      webpush: {
        notification: { tag: claim.jobId.slice(0, 32) },
      },
    });

    successes += response.successCount;
    response.responses.forEach((item, index) => {
      if (item.success) return;
      const code = item.error?.code || 'messaging/unknown';
      if (isInvalidTokenError(code)) {
        invalidTokens.push({ token: tokens[index], code });
      } else {
        retryableFailures += 1;
      }
    });
  }

  if (invalidTokens.length > 0) {
    const deviceSnapshots = await db
      .collection('users')
      .doc(claim.uid)
      .collection('devices')
      .where('enabled', '==', true)
      .get();
    const invalidSet = new Set(invalidTokens.map((item) => item.token));
    const batch = db.batch();
    for (const device of deviceSnapshots.docs) {
      if (invalidSet.has(device.get('fcmToken'))) {
        batch.update(device.ref, {
          enabled: false,
          updatedAt: FieldValue.serverTimestamp(),
        });
      }
    }
    if (!deviceSnapshots.empty) await batch.commit();
  }

  return { successes, retryableFailures, invalidTokenCount: invalidTokens.length };
}

async function finishAsSent(claim) {
  const jobRef = db.collection('notification_jobs').doc(claim.jobId);
  const counterRef = db.doc(claim.counterPath);
  const stateRef = db.doc(claim.statePath);
  await db.runTransaction(async (transaction) => {
    const [jobSnapshot, counterSnapshot, stateSnapshot] = await Promise.all([
      transaction.get(jobRef),
      transaction.get(counterRef),
      transaction.get(stateRef),
    ]);
    if (!jobSnapshot.exists || jobSnapshot.get('status') !== 'processing' || jobSnapshot.get('reserved') !== true) return;

    const counter = counterSnapshot.data() || {};
    const categories = { ...(counter.categories || {}) };
    categories[claim.notificationType] = Number(categories[claim.notificationType] || 0) + 1;
    
    // Contadores: sentCount = intentado enviar, deliveredCount = confirmado por dispositivo
    const sentCount = Number(counter.sentCount || 0) + 1;
    const deliveredCount = Number(counter.deliveredCount || 0);
    
    transaction.set(counterRef, {
      uid: claim.uid,
      localDate: claim.localDate,
      reservedCount: Math.max(0, Number(counter.reservedCount || 0) - 1),
      sentCount: sentCount,
      deliveredCount: deliveredCount,
      categories,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    
    // CAMBIO CLAVE: status = 'accepted' (FCM acepto, pero no confirmado por dispositivo)
    transaction.update(jobRef, {
      status: 'accepted',
      notificationType: claim.notificationType,
      sentAt: FieldValue.serverTimestamp(),
      deviceReceivedAt: null,
      displayedAt: null,
      reasonCode: null,
      reserved: false,
      leaseUntil: FieldValue.delete(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    if (claim.notificationType === 'wellness_recommendation') {
      transaction.set(stateRef, {
        uid: claim.uid,
        lastWellnessSentAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    } else if (!stateSnapshot.exists) {
      transaction.set(stateRef, { uid: claim.uid, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    }
  });
}

async function finishWithoutSend(claim, status, reasonCode, retryDelayMs = null) {
  const jobRef = db.collection('notification_jobs').doc(claim.jobId);
  const counterRef = db.doc(claim.counterPath);
  await db.runTransaction(async (transaction) => {
    const [jobSnapshot, counterSnapshot] = await Promise.all([
      transaction.get(jobRef),
      transaction.get(counterRef),
    ]);
    if (!jobSnapshot.exists || jobSnapshot.get('status') !== 'processing' || jobSnapshot.get('reserved') !== true) return;

    const counter = counterSnapshot.data() || {};
    transaction.set(counterRef, {
      uid: claim.uid,
      localDate: claim.localDate,
      reservedCount: Math.max(0, Number(counter.reservedCount || 0) - 1),
      sentCount: Number(counter.sentCount || 0),
      deliveredCount: Number(counter.deliveredCount || 0),
      categories: counter.categories || {},
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    const update = {
      status,
      reasonCode,
      reserved: false,
      leaseUntil: FieldValue.delete(),
      updatedAt: FieldValue.serverTimestamp(),
    };
    if (retryDelayMs !== null) {
      update.scheduledAt = Timestamp.fromDate(new Date(Date.now() + retryDelayMs));
    }
    transaction.update(jobRef, update);
  });
}

async function processJob(jobSnapshot) {
  let claim;
  try {
    claim = await claimJob(jobSnapshot.ref);
    if (!claim.claimed) return;

    const result = await sendNotification(claim);
    if (result.successes > 0) {
      await finishAsSent(claim);
      return;
    }
    if (result.retryableFailures > 0) {
      if (claim.attempts >= MAX_ATTEMPTS) {
        await finishWithoutSend(claim, 'failed', 'max_attempts_exceeded');
      } else {
        const delay = Math.min(30 * 60 * 1000, 60 * 1000 * (2 ** (claim.attempts - 1)));
        await finishWithoutSend(claim, 'retryable', 'fcm_temporary_failure', delay);
      }
      return;
    }
    await finishWithoutSend(claim, 'skipped', 'no_valid_devices');
  } catch (error) {
    console.error('Notification job processing failed:', {
      jobId: jobSnapshot.id,
      code: error?.code || 'unknown',
    });
    if (!claim?.claimed) return;
    if (claim.attempts >= MAX_ATTEMPTS) {
      await finishWithoutSend(claim, 'failed', 'max_attempts_exceeded');
    } else {
      const delay = Math.min(30 * 60 * 1000, 60 * 1000 * (2 ** (claim.attempts - 1)));
      await finishWithoutSend(claim, 'retryable', 'processing_error', delay);
    }
  }
}

async function processDueJobsForStatus(status) {
  // Incluir estados 'accepted' para reprocesar si es necesario
  const validStatuses = ['scheduled', 'retryable'];
  if (status === 'accepted') validStatuses.push('accepted');
  
  const snapshot = await db
    .collection('notification_jobs')
    .where('status', 'in', validStatuses)
    .where('scheduledAt', '<=', Timestamp.now())
    .orderBy('scheduledAt', 'asc')
    .limit(MAX_JOBS_PER_RUN)
    .get();
  for (let start = 0; start < snapshot.docs.length; start += 10) {
    await Promise.all(snapshot.docs.slice(start, start + 10).map(processJob));
  }
}

async function processJobsWithExpiredLeases() {
  const snapshot = await db
    .collection('notification_jobs')
    .where('status', '==', 'processing')
    .where('leaseUntil', '<=', Timestamp.now())
    .orderBy('leaseUntil', 'asc')
    .limit(MAX_JOBS_PER_RUN)
    .get();
  for (let start = 0; start < snapshot.docs.length; start += 10) {
    await Promise.all(snapshot.docs.slice(start, start + 10).map(processJob));
  }
}

/**
 * Monitorea jobs en estado 'accepted' que no han recibido confirmacion
 * de entrega del dispositivo despues del timeout configurado.
 */
async function monitorDeliveryTimeouts() {
  const timeoutMs = DELIVERY_TIMEOUT_MINUTES * 60 * 1000;
  const timeoutThreshold = Timestamp.fromDate(new Date(Date.now() - timeoutMs));

  // Buscar jobs aceptados sin confirmacion de dispositivo
  const acceptedJobs = await db
    .collection('notification_jobs')
    .where('status', '==', 'accepted')
    .where('sentAt', '<', timeoutThreshold)
    .where('deviceReceivedAt', '==', null)
    .limit(500)
    .get();

  if (acceptedJobs.empty) return;

  console.log(`Procesando ${acceptedJobs.docs.length} jobs con timeout de entrega`);

  // Agrupar por usuario para actualizar contadores
  const jobsByUser = new Map();
  for (const doc of acceptedJobs.docs) {
    const job = doc.data();
    const userKey = `${job.uid}_${job.localDate}`;
    if (!jobsByUser.has(userKey)) {
      jobsByUser.set(userKey, []);
    }
    jobsByUser.get(userKey).push(doc);
  }

  // Procesar en lotes
  for (const [userKey, docs] of jobsByUser) {
    const batch = db.batch();
    for (const doc of docs) {
      const job = doc.data();
      
      // Marcar como timeout
      batch.update(doc.ref, {
        status: 'delivery_timeout',
        reasonCode: 'device_no_ack',
        updatedAt: FieldValue.serverTimestamp(),
      });

      // Actualizar contador diario (decrementar deliveredCount si aplica)
      const counterRef = db.collection('notification_daily_counters').doc(userKey);
      batch.set(counterRef, {
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    }
    await batch.commit();
  }
}

/**
 * Actualiza el estado de un job a 'delivered' cuando el dispositivo confirma recepcion
 * @param {string} notificationId - ID del notification job
 * @param {string} uid - User ID para validacion
 */
async function markJobAsDelivered(notificationId, uid) {
  const jobRef = db.collection('notification_jobs').doc(notificationId);
  
  await db.runTransaction(async (transaction) => {
    const jobSnapshot = await transaction.get(jobRef);
    if (!jobSnapshot.exists) return;
    
    const job = jobSnapshot.data();
    
    // Validar que el job pertenece al usuario
    if (job.uid !== uid) {
      throw new Error('Notification job does not belong to user');
    }
    
    // Solo actualizar si esta en estado 'accepted' (FCM acepto pero no confirmado)
    if (job.status !== 'accepted') return;
    
    // Actualizar job
    transaction.update(jobRef, {
      status: 'delivered',
      deviceReceivedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });

    // Actualizar contador diario
    const counterRef = db.collection('notification_daily_counters').doc(`${uid}_${job.localDate}`);
    const counterSnapshot = await transaction.get(counterRef);
    const counter = counterSnapshot.data() || {};
    
    transaction.set(counterRef, {
      uid: job.uid,
      localDate: job.localDate,
      deliveredCount: Number(counter.deliveredCount || 0) + 1,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
  });
}

/**
 * Actualiza el estado de un job a 'displayed' cuando el usuario interactua
 * @param {string} notificationId - ID del notification job
 * @param {string} uid - User ID para validacion
 */
async function markJobAsDisplayed(notificationId, uid) {
  const jobRef = db.collection('notification_jobs').doc(notificationId);
  
  await db.runTransaction(async (transaction) => {
    const jobSnapshot = await transaction.get(jobRef);
    if (!jobSnapshot.exists) return;
    
    const job = jobSnapshot.data();
    
    // Validar que el job pertenece al usuario
    if (job.uid !== uid) {
      throw new Error('Notification job does not belong to user');
    }
    
    // Solo actualizar si esta en estado 'delivered' o 'accepted'
    if (job.status !== 'delivered' && job.status !== 'accepted') return;
    
    const newStatus = job.status === 'accepted' ? 'displayed' : 'displayed';
    
    transaction.update(jobRef, {
      status: newStatus,
      displayedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

/**
 * Marca un job como 'delivery_failed' cuando el cliente falla al procesar o
 * mostrar la notificación recibida.
 * @param {string} notificationId - ID del notification job
 * @param {string} uid - User ID para validacion
 * @param {string} reasonCode - Codigo de motivo normalizado
 * @param {string|null} failureReason - Detalle tecnico acotado del fallo
 */
async function markJobAsDeliveryFailed(
  notificationId,
  uid,
  reasonCode,
  failureReason = null,
) {
  const normalizedReasonCode = CLIENT_FAILURE_REASON_CODES.has(reasonCode)
    ? reasonCode
    : 'local_display_failed';
  const sanitizedDetail =
    typeof failureReason === 'string' && failureReason.trim().length > 0
      ? failureReason.trim().slice(0, 120)
      : null;

  const jobRef = db.collection('notification_jobs').doc(notificationId);

  await db.runTransaction(async (transaction) => {
    const jobSnapshot = await transaction.get(jobRef);
    if (!jobSnapshot.exists) return;

    const job = jobSnapshot.data();

    if (job.uid !== uid) {
      throw new Error('Notification job does not belong to user');
    }

    if (job.status !== 'accepted' && job.status !== 'delivered') return;

    // Si _recordDelivery ya había marcado el job como 'delivered', ajustamos el
    // contador diario antes de pasarlo a 'delivery_failed'.
    if (
      job.status === 'delivered' &&
      typeof job.localDate === 'string' &&
      job.localDate.length === 10
    ) {
      const counterRef = db
        .collection('notification_daily_counters')
        .doc(`${uid}_${job.localDate}`);
      const counterSnapshot = await transaction.get(counterRef);
      const counter = counterSnapshot.data() || {};

      transaction.set(
        counterRef,
        {
          uid: job.uid,
          localDate: job.localDate,
          deliveredCount: Math.max(0, Number(counter.deliveredCount || 0) - 1),
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
    }

    transaction.update(jobRef, {
      status: 'delivery_failed',
      reasonCode: normalizedReasonCode,
      failureReason: sanitizedDetail,
      failedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

async function deleteOldNotificationRecords() {
  const cutoffDate = new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
  const cutoffTimestamp = Timestamp.fromDate(cutoffDate);
  const cutoffLocalDate = localDateKey(cutoffDate, DEFAULT_TIMEZONE);
  
  // Incluir nuevos estados en la limpieza
  const terminalStatuses = ['accepted', 'delivered', 'displayed', 'sent', 'skipped', 'failed', 'delivery_timeout', 'delivery_failed'];
  
  const [jobs, counters, openEvents] = await Promise.all([
    db.collection('notification_jobs')
      .where('status', 'in', terminalStatuses)
      .where('createdAt', '<', cutoffTimestamp)
      .limit(450)
      .get(),
    db.collection('notification_daily_counters')
      .where('localDate', '<', cutoffLocalDate)
      .limit(450)
      .get(),
    db.collection('notification_open_events')
      .where('openedAt', '<', cutoffTimestamp)
      .limit(450)
      .get(),
  ]);
  const oldDocuments = [
    ...jobs.docs,
    ...counters.docs,
    ...openEvents.docs,
  ];

  // Firestore acepta como máximo 500 escrituras por lote.
  for (let start = 0; start < oldDocuments.length; start += 450) {
    const batch = db.batch();
    for (const document of oldDocuments.slice(start, start + 450)) {
      batch.delete(document.ref);
    }
    await batch.commit();
  }
}

// ============================================================================
// EXPORTS
// ============================================================================

exports.planNotificationJobs = onSchedule(
  { schedule: 'every 6 hours', region: REGION, maxInstances: 1, timeoutSeconds: 540 },
  async () => {
    const preferences = await db.collectionGroup('notification_preferences').get();
    const enabled = preferences.docs.filter((document) =>
      document.id === 'settings' && document.get('enabled') === true,
    );
    for (let start = 0; start < enabled.length; start += 20) {
      await Promise.all(enabled.slice(start, start + 20).map((document) =>
        planUserNotifications(document.ref.parent.parent.id, document.data()),
      ));
    }
  },
);

exports.processDueNotificationJobs = onSchedule(
  { schedule: 'every 5 minutes', region: REGION, maxInstances: 2, timeoutSeconds: 300 },
  async () => {
    await processDueJobsForStatus('scheduled');
    await processDueJobsForStatus('retryable');
    await processJobsWithExpiredLeases();
  },
);

exports.pruneNotificationRecords = onSchedule(
  { schedule: 'every 24 hours', region: REGION, maxInstances: 1 },
  deleteOldNotificationRecords,
);

// Nueva funcion programada para monitorear timeouts de entrega
exports.monitorDeliveryTimeouts = onSchedule(
  { schedule: 'every 15 minutes', region: REGION, maxInstances: 1, timeoutSeconds: 300 },
  monitorDeliveryTimeouts,
);

exports.refreshNotificationPlanAfterPreferenceChange = onDocumentWritten(
  {
    document: 'users/{uid}/notification_preferences/settings',
    region: REGION,
    maxInstances: 10,
  },
  async (event) => {
    const before = event.data?.before?.data();
    const after = event.data?.after?.data();
    if (!after) {
      await cancelPendingJobs(event.params.uid);
      return;
    }
    if (before && !changedSchedulingPreferences(before, after)) return;
    await cancelPendingJobs(event.params.uid);
    if (after.enabled === true) {
      await planUserNotifications(event.params.uid, after);
    }
  },
);

exports.refreshNotificationPlanAfterMood = onDocumentCreated(
  { document: 'moods/{uid}/moods/{moodId}', region: REGION, maxInstances: 10 },
  async (event) => refreshPlanForUser(event.params.uid),
);

exports.refreshNotificationPlanAfterMissionChange = onDocumentWritten(
  {
    document: 'user_regulation_missions/{uid}/dates/{localDate}',
    region: REGION,
    maxInstances: 10,
  },
  async (event) => refreshPlanForUser(event.params.uid),
);

// Exportar funciones para ser llamadas desde notification_metrics.js
exports._markJobAsDelivered = markJobAsDelivered;
exports._markJobAsDisplayed = markJobAsDisplayed;
exports._markJobAsDeliveryFailed = markJobAsDeliveryFailed;
exports._VALID_JOB_STATUSES = VALID_JOB_STATUSES;
exports._CLIENT_FAILURE_REASON_CODES = CLIENT_FAILURE_REASON_CODES;
