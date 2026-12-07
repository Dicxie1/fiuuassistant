import '../repository/notification_repository.dart';

class RegisterNotificationDevice {
  final NotificationRepository _repository;

  const RegisterNotificationDevice(this._repository);

  Future<void> call() {
    return _repository.registerCurrentDevice();
  }
}
