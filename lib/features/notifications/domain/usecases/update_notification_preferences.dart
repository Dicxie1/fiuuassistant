import '../entities/notification_preferences.dart';
import '../repository/notification_repository.dart';

class UpdateNotificationPreferences {
  final NotificationRepository _repository;

  const UpdateNotificationPreferences(this._repository);

  Future<void> call(NotificationPreferences preferences) {
    return _repository.updatePreferences(preferences);
  }
}
