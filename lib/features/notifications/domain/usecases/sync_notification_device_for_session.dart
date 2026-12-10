import '../enums/notification_device_sync_result.dart';
import '../repository/notification_repository.dart';

class SyncNotificationDeviceForSession {
  final NotificationRepository _repository;
  const SyncNotificationDeviceForSession(this._repository);

  Future<NotificationDeviceSyncResult> call({String? expectedUserId}) {
    return _repository.syncCurrentDeviceWithServer(
      expectedUserId: expectedUserId,
    );
  }
}
