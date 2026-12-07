import '../entities/notification_preferences.dart';
import '../repository/notification_repository.dart';

class GetNotificationPreferences {
  final NotificationRepository _repository;

  const GetNotificationPreferences(this._repository);

  Future<NotificationPreferences> call() {
    return _repository.getPreferences();
  }
}
