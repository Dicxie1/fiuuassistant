import '../entities/notification_metrics.dart';

abstract interface class NotificationMetricsQueryRepository {
  Future<NotificationMetrics> getMetrics({required int days});
}
