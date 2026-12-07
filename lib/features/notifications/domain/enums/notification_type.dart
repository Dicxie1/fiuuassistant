enum NotificationType {
  moodReminder('mood_reminder'),
  missionReminder('mission_reminder'),
  wellnessRecommendation('wellness_recommendation'),
  unknown('unknown');

  const NotificationType(this.value);

  final String value;

  static NotificationType fromValue(Object? value) {
    if (value is! String) return NotificationType.unknown;

    for (final type in NotificationType.values) {
      if (type.value == value) return type;
    }
    return NotificationType.unknown;
  }
}
