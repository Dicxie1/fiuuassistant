import '../enums/notification_permission_status.dart';
import '../repository/notification_repository.dart';

class RequestNotificationPermission {
  final NotificationRepository _repository;

  const RequestNotificationPermission(this._repository);

  Future<NotificationPermissionStatus> call() {
    return _repository.requestPermission();
  }
}
