import '../entities/notification_preferences.dart';
import '../enums/notification_permission_status.dart';

abstract class NotificationRepository {
  Future<NotificationPermissionStatus> requestPermission();

  Future<NotificationPermissionStatus> getPermissionStatus();

  Future<void> registerCurrentDevice();

  Future<void> unregisterCurrentDevice();

  Future<NotificationPreferences> getPreferences();

  Future<void> updatePreferences(NotificationPreferences preferences);
}
