import '../enums/notification_schedule_mode.dart';

class NotificationPreferences {
  final bool enabled;
  final bool moodReminders;
  final bool missionReminders;
  final bool wellnessRecommendations;
  final NotificationScheduleMode scheduleMode;
  final String morningTime;
  final String afternoonTime;
  final String timezone;

  final bool quietHoursEnabled;
  final String quietHoursStart;
  final String quietHoursEnd;
  final int maxNotificationsPerDay;
  const NotificationPreferences({
    this.enabled = false,
    this.moodReminders = true,
    this.missionReminders = true,
    this.wellnessRecommendations = false,
    this.scheduleMode = NotificationScheduleMode.mixed,
    this.morningTime = "08:00",
    this.afternoonTime = "15:00",
    this.timezone = "America/Managua",
    this.quietHoursEnabled = true,
    this.quietHoursStart = "21:00",
    this.quietHoursEnd = "07:00",
    this.maxNotificationsPerDay = 2,
  });

  NotificationPreferences copyWith({
    bool? enabled,
    bool? moodReminders,
    bool? missionReminders,
    bool? wellnessRecommendations,
    NotificationScheduleMode? scheduleMode,
    String? morningTime,
    String? afternoonTime,
    String? timezone,
    bool? quietHoursEnabled,
    String? quietHoursStart,
    String? quietHoursEnd,
    int? maxNotificationsPerDay,
  }) {
    return NotificationPreferences(
      enabled: enabled ?? this.enabled,
      moodReminders: moodReminders ?? this.moodReminders,
      missionReminders: missionReminders ?? this.missionReminders,
      wellnessRecommendations:
          wellnessRecommendations ?? this.wellnessRecommendations,
      scheduleMode: scheduleMode ?? this.scheduleMode,
      morningTime: morningTime ?? this.morningTime,
      afternoonTime: afternoonTime ?? this.afternoonTime,
      timezone: timezone ?? this.timezone,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      maxNotificationsPerDay:
          maxNotificationsPerDay ?? this.maxNotificationsPerDay,
    );
  }
}
