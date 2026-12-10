import 'notification_metric_day.dart';

class NotificationMetrics {
  const NotificationMetrics({
    required this.days,
    required this.fromLocalDate,
    required this.toLocalDate,
    required this.totalSent,
    required this.totalOpened,
    required this.totalFailed,
    required this.totalRetryable,
    required this.byType,
    required this.failedByReason,
    required this.retryableByReason,
    required this.daily,
  });

  final int days;
  final String fromLocalDate;
  final String toLocalDate;
  final int totalSent;
  final int totalOpened;
  final int totalFailed;
  final int totalRetryable;
  final Map<String, int> byType;
  final Map<String, int> failedByReason;
  final Map<String, int> retryableByReason;
  final List<NotificationMetricDay> daily;

  double get openRate => totalSent == 0 ? 0 : totalOpened / totalSent;
}
