import '../entities/notification_preferences.dart';
import '../enums/notification_permission_status.dart';
import '../enums/notification_device_sync_result.dart';

abstract class NotificationRepository {
  Future<NotificationPermissionStatus> requestPermission();

  Future<NotificationPermissionStatus> getPermissionStatus();

  Future<void> registerCurrentDevice();

  Future<void> unregisterCurrentDevice();

  Future<NotificationPreferences> getPreferences();

  Future<void> updatePreferences(NotificationPreferences preferences);
  Future<NotificationDeviceSyncResult> syncCurrentDeviceWithServer({
    String? expectedUserId,
  });
}
