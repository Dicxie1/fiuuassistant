const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { HttpsError, onCall } = require('firebase-functions/v2/https');

const db = getFirestore();
const REGION = 'us-central1';
const REPORTING_TIMEZONE = 'America/Managua';
const MAX_METRIC_DAYS = 30;
const METRIC_PAGE_SIZE = 1000;
const MAX_METRIC_DOCUMENTS = 50000;

const allowedSources = new Set([
  'remote_background',
  'remote_terminated',
  'local_notification',
]);

const allowedPlatforms = new Set([
  'web',
  'android',
  'ios',
  'macos',
  'windows',
  'linux',
  'fuchsia',
]);

// Importar funciones de notifications.js para actualizar estado de jobs
const notificationsExports = require('./notifications');
const {
  _markJobAsDelivered,
  _markJobAsDisplayed,
  _markJobAsDeliveryFailed,
  _CLIENT_FAILURE_REASON_CODES,
} = notificationsExports;

function reportDateKey(instant) {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone: REPORTING_TIMEZONE,
    calendar: 'gregory',
    numberingSystem: 'latn',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(instant);
  const values = Object.fromEntries(parts.map((part) => [part.type, part.value]));
  return `${values.year}-${values.month}-${values.day}`;
}

function shiftDateKey(dateKey, offsetDays) {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateKey);
  if (!match) throw new Error('Fecha de reporte no válida.');
  const date = new Date(
    Date.UTC(
      Number(match[1]),
      Number(match[2]) - 1,
      Number(match[3]) + offsetDays,
    ),
  );
  return date.toISOString().slice(0, 10);
}

function nonNegativeCount(value) {
  const count = Number(value);
  return Number.isFinite(count) && count > 0 ? Math.floor(count) : 0;
}

function assertNotificationEventContext(request, unauthenticatedMessage) {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', unauthenticatedMessage);
  }

  const data = request.data || {};
  const { notificationId, platform } = data;

  // El backend crea los IDs de notification_jobs como SHA-256.
  if (
    typeof notificationId !== 'string' ||
    !/^[a-f0-9]{64}$/.test(notificationId)
  ) {
    throw new HttpsError(
      'invalid-argument',
      'El ID de notificación no es válido.',
    );
  }

  if (!allowedPlatforms.has(platform)) {
    throw new HttpsError('invalid-argument', 'La plataforma no es válida.');
  }

  return { uid, notificationId, platform, data };
}

/**
 * Registra que el dispositivo RECIBIO la notificacion (no solo que FCM la acepto)
 * Esto actualiza el estado del job de 'accepted' -> 'delivered'
 */
exports.recordNotificationDelivery = onCall(
  {
    region: REGION,
    maxInstances: 10,
  },
  async (request) => {
    const { uid, notificationId } = assertNotificationEventContext(
      request,
      'Debes iniciar sesión para registrar la recepción.',
    );

    try {
      await _markJobAsDelivered(notificationId, uid);
      return { recorded: true };
    } catch (error) {
      // Si el job no existe o no pertenece al usuario, no revelar informacion
      if (error.message.includes('does not belong to user')) {
        throw new HttpsError(
          'not-found',
          'No se encontró la notificación para esta cuenta.',
        );
      }
      throw new HttpsError(
        'internal',
        'No se pudo registrar la recepción de la notificación.',
      );
    }
  },
);

/**
 * Registra que el cliente fallo al procesar o mostrar la notificacion recibida.
 * Esto actualiza el estado del job de 'accepted' o 'delivered' -> 'delivery_failed'.
 */
exports.recordNotificationDeliveryFailure = onCall(
  {
    region: REGION,
    maxInstances: 10,
  },
  async (request) => {
    const { uid, notificationId, data } = assertNotificationEventContext(
      request,
      'Debes iniciar sesión para registrar el fallo de entrega.',
    );

    const { reasonCode, failureReason } = data;
    if (
      typeof reasonCode !== 'string' ||
      !_CLIENT_FAILURE_REASON_CODES.has(reasonCode)
    ) {
      throw new HttpsError(
        'invalid-argument',
        'El código de motivo del fallo no es válido.',
      );
    }

    if (failureReason != null && typeof failureReason !== 'string') {
      throw new HttpsError(
        'invalid-argument',
        'El detalle del fallo debe ser texto.',
      );
    }

    try {
      await _markJobAsDeliveryFailed(
        notificationId,
        uid,
        reasonCode,
        failureReason ?? null,
      );
      return { recorded: true };
    } catch (error) {
      if (error.message.includes('does not belong to user')) {
        throw new HttpsError(
          'not-found',
          'No se encontró la notificación para esta cuenta.',
        );
      }
      throw new HttpsError(
        'internal',
        'No se pudo registrar el fallo de entrega de la notificación.',
      );
    }
  },
);

/**
 * Registra que el usuario INTERACTUO con la notificacion (la abrio)
 * Esto actualiza el estado del job de 'delivered' -> 'displayed' o 'accepted' -> 'displayed'
 */
exports.recordNotificationOpen = onCall(
  {
    region: 'us-central1',
    maxInstances: 10,
  },
  async (request) => {
    const uid = request.auth?.uid;

    if (!uid) {
      throw new HttpsError(
        'unauthenticated',
        'Debes iniciar sesión para registrar la apertura.',
      );
    }

    const { notificationId, source, platform } = request.data || {};

    // El backend crea los IDs de notification_jobs como SHA-256.
    if (
      typeof notificationId !== 'string' ||
      !/^[a-f0-9]{64}$/.test(notificationId)
    ) {
      throw new HttpsError(
        'invalid-argument',
        'El ID de notificación no es válido.',
      );
    }

    if (!allowedSources.has(source)) {
      throw new HttpsError('invalid-argument', 'El origen de apertura no es válido.');
    }

    if (!allowedPlatforms.has(platform)) {
      throw new HttpsError('invalid-argument', 'La plataforma no es válida.');
    }

    const jobRef = db.collection('notification_jobs').doc(notificationId);
    const openRef = db.collection('notification_open_events').doc(notificationId);

    return db.runTransaction(async (transaction) => {
      const [jobSnapshot, openSnapshot] = await Promise.all([
        transaction.get(jobRef),
        transaction.get(openRef),
      ]);

      // No revela si el ID existe para otra cuenta.
      const job = jobSnapshot.data();
      if (!jobSnapshot.exists || job?.uid !== uid) {
        throw new HttpsError(
          'not-found',
          'No se encontró la notificación para esta cuenta.',
        );
      }

      // ACEPTAR: 'accepted', 'delivered' (ya no solo 'sent')
      // 'accepted' = FCM acepto pero dispositivo no confirmo recepcion
      // 'delivered' = Dispositivo confirmo recepcion
      const validStatuses = ['accepted', 'delivered'];
      if (!validStatuses.includes(job.status)) {
        throw new HttpsError(
          'failed-precondition',
          `La notificación no está en un estado válido para apertura. Estado actual: ${job.status}`,
        );
      }

      // Ya se guardó la primera apertura de este trabajo.
      if (openSnapshot.exists) {
        return { recorded: false };
      }

      const localDate = job.localDate;
      if (typeof localDate !== 'string' || localDate.length !== 10) {
        throw new HttpsError(
          'failed-precondition',
          'El trabajo no tiene una fecha local válida.',
        );
      }

      const counterRef = db
        .collection('notification_daily_counters')
        .doc(`${uid}_${localDate}`);

      transaction.create(openRef, {
        uid,
        notificationId,
        localDate,
        notificationType: job.notificationType || 'unknown',
        source,
        platform,
        openedAt: FieldValue.serverTimestamp(),
      });

      transaction.set(
        counterRef,
        {
          uid,
          localDate,
          openCount: FieldValue.increment(1),
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );

      // Marcar el job como 'displayed' (el usuario interactuo)
      transaction.update(jobRef, {
        status: 'displayed',
        displayedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });

      return { recorded: true };
    });
  },
);

exports.getNotificationMetrics = onCall(
  {
    region: REGION,
    maxInstances: 2,
    timeoutSeconds: 120,
  },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError(
        'unauthenticated',
        'Debes iniciar sesión para consultar las métricas.',
      );
    }

    const days = request.data?.days;
    if (![7, MAX_METRIC_DAYS].includes(days)) {
      throw new HttpsError(
        'invalid-argument',
        'El periodo debe ser de 7 o 30 días.',
      );
    }

    const profileSnapshot = await db.collection('users').doc(uid).get();
    const profile = profileSnapshot.data() || {};
    if (
      !profileSnapshot.exists ||
      profile.status !== 'active' ||
      profile.role !== 'admin'
    ) {
      throw new HttpsError(
        'permission-denied',
        'Solo un administrador activo puede consultar estas métricas.',
      );
    }

    const toLocalDate = reportDateKey(new Date());
    const fromLocalDate = shiftDateKey(toLocalDate, -(days - 1));
    const dailyTotals = new Map();
    for (let offset = 0; offset < days; offset += 1) {
      const localDate = shiftDateKey(fromLocalDate, offset);
      dailyTotals.set(localDate, {
        localDate,
        sentCount: 0,
        deliveredCount: 0,
        openCount: 0,
        failedCount: 0,
        retryableCount: 0,
        timeoutCount: 0,
      });
    }

    const byType = {};
    const failedByReason = {};
    const retryableByReason = {};
    const timeoutByReason = {};
    let totalSent = 0;
    let totalDelivered = 0;
    let totalOpened = 0;
    let totalFailed = 0;
    let totalRetryable = 0;
    let totalTimeout = 0;
    let lastDocument = null;
    let documentsRead = 0;

    // Consultar contadores diarios para sentCount, deliveredCount, openCount
    while (true) {
      let query = db
        .collection('notification_daily_counters')
        .where('localDate', '>=', fromLocalDate)
        .where('localDate', '<=', toLocalDate)
        .orderBy('localDate', 'asc')
        .select('localDate', 'sentCount', 'deliveredCount', 'openCount', 'categories')
        .limit(METRIC_PAGE_SIZE);

      if (lastDocument) query = query.startAfter(lastDocument);

      const page = await query.get();
      if (page.empty) break;

      documentsRead += page.size;
      if (documentsRead > MAX_METRIC_DOCUMENTS) {
        throw new HttpsError(
          'resource-exhausted',
          'El periodo contiene demasiados registros para una consulta. Reduce el rango.',
        );
      }

      for (const document of page.docs) {
        const data = document.data();
        const localDate = data.localDate;
        const sentCount = nonNegativeCount(data.sentCount);
        const deliveredCount = nonNegativeCount(data.deliveredCount);
        const openCount = nonNegativeCount(data.openCount);
        const day = dailyTotals.get(localDate);

        totalSent += sentCount;
        totalDelivered += deliveredCount;
        totalOpened += openCount;
        if (day) {
          day.sentCount += sentCount;
          day.deliveredCount += deliveredCount;
          day.openCount += openCount;
        }

        const categories = data.categories;
        if (categories && typeof categories === 'object') {
          for (const [type, count] of Object.entries(categories)) {
            byType[type] = (byType[type] || 0) + nonNegativeCount(count);
          }
        }
      }

      lastDocument = page.docs[page.docs.length - 1];
      if (page.size < METRIC_PAGE_SIZE) break;
    }

    // Reiniciar para consultar jobs fallidos, retryable y timeout
    lastDocument = null;
    documentsRead = 0;
    while (true) {
      let query = db
        .collection('notification_jobs')
        .where('status', 'in', ['failed', 'retryable', 'delivery_timeout', 'delivery_failed'])
        .where('localDate', '>=', fromLocalDate)
        .where('localDate', '<=', toLocalDate)
        .orderBy('localDate', 'asc')
        .select('localDate', 'status', 'reasonCode')
        .limit(METRIC_PAGE_SIZE);

      if (lastDocument) query = query.startAfter(lastDocument);

      const page = await query.get();
      if (page.empty) break;

      documentsRead += page.size;
      if (documentsRead > MAX_METRIC_DOCUMENTS) {
        throw new HttpsError(
          'resource-exhausted',
          'Hay demasiados trabajos fallidos para consultar este periodo.',
        );
      }

      for (const document of page.docs) {
        const job = document.data();
        const localDate = job.localDate;
        const status = job.status;
        const reasonCode = typeof job.reasonCode === 'string' && job.reasonCode
          ? job.reasonCode
          : 'unknown';
        const day = dailyTotals.get(localDate);

        if (status === 'failed') {
          totalFailed += 1;
          failedByReason[reasonCode] = (failedByReason[reasonCode] || 0) + 1;
          if (day) day.failedCount += 1;
        } else if (status === 'retryable') {
          totalRetryable += 1;
          retryableByReason[reasonCode] =
            (retryableByReason[reasonCode] || 0) + 1;
          if (day) day.retryableCount += 1;
        } else if (status === 'delivery_timeout') {
          totalTimeout += 1;
          timeoutByReason[reasonCode] = (timeoutByReason[reasonCode] || 0) + 1;
          if (day) day.timeoutCount += 1;
        } else if (status === 'delivery_failed') {
          totalFailed += 1;
          failedByReason[reasonCode] = (failedByReason[reasonCode] || 0) + 1;
          if (day) day.failedCount += 1;
        }
      }

      lastDocument = page.docs[page.docs.length - 1];
      if (page.size < METRIC_PAGE_SIZE) break;
    }

    return {
      days,
      fromLocalDate,
      toLocalDate,
      totalSent,
      totalDelivered,
      totalOpened,
      totalFailed,
      totalRetryable,
      totalTimeout,
      deliveryRate: totalSent > 0 ? (totalDelivered / totalSent) : 0,
      displayRate: totalDelivered > 0 ? (totalOpened / totalDelivered) : 0,
      byType,
      failedByReason,
      retryableByReason,
      timeoutByReason,
      daily: [...dailyTotals.values()],
    };
  },
);
