import '../entities/notification_metrics.dart';
import '../repository/notification_metrics_query_repository.dart';

class GetNotificationMetrics {
  const GetNotificationMetrics(this._repository);

  final NotificationMetricsQueryRepository _repository;

  Future<NotificationMetrics> call({required int days}) {
    return _repository.getMetrics(days: days);
  }
}
