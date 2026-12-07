import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fiuuassistant/core/time/user_time_zone.dart';
import '../../domain/entities/notification_preferences.dart';
import '../../domain/enums/notification_schedule_mode.dart';

class NotificationPreferencesModel extends NotificationPreferences {
  const NotificationPreferencesModel({
    super.enabled,
    super.moodReminders,
    super.missionReminders,
    super.wellnessRecommendations,
    super.scheduleMode,
    super.morningTime,
    super.afternoonTime,
    super.timezone,
    super.quietHoursEnabled,
    super.quietHoursStart,
    super.quietHoursEnd,
    super.maxNotificationsPerDay,
  });

  factory NotificationPreferencesModel.fromMap(Map<String, dynamic> map) {
    return NotificationPreferencesModel(
      enabled: map['enabled'] as bool? ?? false,
      moodReminders: map['moodReminders'] as bool? ?? true,
      missionReminders: map['missionReminders'] as bool? ?? true,
      wellnessRecommendations: map['wellnessRecommendations'] as bool? ?? false,
      scheduleMode: NotificationScheduleMode.values.firstWhere(
        (mode) => mode.name == map['scheduleMode'],
        orElse: () => NotificationScheduleMode.mixed,
      ),
      morningTime: map['morningTime'] as String? ?? '08:00',
      afternoonTime: map['afternoonTime'] as String? ?? '15:00',
      timezone: UserTimeZone.normalize(map['timezone'] as String?),
      quietHoursEnabled: map['quietHoursEnabled'] as bool? ?? true,
      quietHoursStart: map['quietHoursStart'] as String? ?? '21:00',
      quietHoursEnd: map['quietHoursEnd'] as String? ?? '07:00',
      maxNotificationsPerDay:
          (map['maxNotificationsPerDay'] as num?)?.toInt() ?? 2,
    );
  }

  factory NotificationPreferencesModel.fromEntity(
    NotificationPreferences entity,
  ) {
    return NotificationPreferencesModel(
      enabled: entity.enabled,
      moodReminders: entity.moodReminders,
      missionReminders: entity.missionReminders,
      wellnessRecommendations: entity.wellnessRecommendations,
      scheduleMode: entity.scheduleMode,
      morningTime: entity.morningTime,
      afternoonTime: entity.afternoonTime,
      timezone: entity.timezone,
      quietHoursEnabled: entity.quietHoursEnabled,
      quietHoursStart: entity.quietHoursStart,
      quietHoursEnd: entity.quietHoursEnd,
      maxNotificationsPerDay: entity.maxNotificationsPerDay,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'enabled': enabled,
      'moodReminders': moodReminders,
      'missionReminders': missionReminders,
      'wellnessRecommendations': wellnessRecommendations,
      'scheduleMode': scheduleMode.name,
      'morningTime': morningTime,
      'afternoonTime': afternoonTime,
      'timezone': timezone,
      'quietHoursEnabled': quietHoursEnabled,
      'quietHoursStart': quietHoursStart,
      'quietHoursEnd': quietHoursEnd,
      'maxNotificationsPerDay': maxNotificationsPerDay,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
