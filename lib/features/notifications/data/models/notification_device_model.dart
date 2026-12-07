class NotificationDeviceModel {
  final String deviceId;
  final String fcmToken;
  final String platform;
  final bool enabled;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastSeenAt;

  const NotificationDeviceModel({
    required this.deviceId,
    required this.fcmToken,
    required this.platform,
    required this.enabled,
    this.createdAt,
    this.updatedAt,
    this.lastSeenAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'deviceId': deviceId,
      'fcmToken': fcmToken,
      'platform': platform,
      'enabled': enabled,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'lastSeenAt': lastSeenAt,
    };
  }
}