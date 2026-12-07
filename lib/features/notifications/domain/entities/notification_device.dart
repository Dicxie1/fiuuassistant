class NotificationDevice {
  final String deviceId;
  final String fcmToken;
  final String platform;
  final bool enabled;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastSeenAt;

  const NotificationDevice({
    required this.deviceId,
    required this.fcmToken,
    required this.platform,
    required this.enabled,
    this.createdAt,
    this.updatedAt,
    this.lastSeenAt,
  });
}
