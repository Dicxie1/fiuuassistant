import '../enums/notification_permission_status.dart';
import '../repository/notification_repository.dart';

class GetNotificationPermissionStatus {
  final NotificationRepository _repository;

  const GetNotificationPermissionStatus(this._repository);

  Future<NotificationPermissionStatus> call() {
    return _repository.getPermissionStatus();
  }
}
