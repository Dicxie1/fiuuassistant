import '../repository/notification_repository.dart';

class UnregisterNotificationDevice {
  final NotificationRepository _repository;

  const UnregisterNotificationDevice(this._repository);

  Future<void> call() {
    return _repository.unregisterCurrentDevice();
  }
}
