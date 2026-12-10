import '../enums/notification_open_source.dart';
import '../enums/notification_type.dart';
import '../repository/notification_metrics_repository.dart';

class RecordNotificationOpen {
  const RecordNotificationOpen(this._repository);

  final NotificationMetricsRepository _repository;

  Future<void> call({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  }) {
    return _repository.recordOpen(
      notificationId: notificationId,
      type: type,
      source: source,
      platform: platform,
    );
  }
}