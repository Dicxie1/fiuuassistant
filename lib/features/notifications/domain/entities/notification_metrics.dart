import 'notification_metric_day.dart';

class NotificationMetrics {
  const NotificationMetrics({
    required this.days,
    required this.fromLocalDate,
    required this.toLocalDate,
    required this.totalSent,
    this.totalDelivered = 0,
    required this.totalOpened,
    required this.totalFailed,
    required this.totalRetryable,
    this.totalTimeout = 0,
    required this.byType,
    required this.failedByReason,
    required this.retryableByReason,
    this.timeoutByReason = const <String, int>{},
    required this.daily,
  });

  final int days;
  final String fromLocalDate;
  final String toLocalDate;
  final int totalSent;
  final int totalDelivered;
  final int totalOpened;
  final int totalFailed;
  final int totalRetryable;
  final int totalTimeout;
  final Map<String, int> byType;
  final Map<String, int> failedByReason;
  final Map<String, int> retryableByReason;
  final Map<String, int> timeoutByReason;
  final List<NotificationMetricDay> daily;

  double get deliveryRate => totalSent == 0 ? 0 : totalDelivered / totalSent;

  double get displayRate =>
      totalDelivered == 0 ? 0 : totalOpened / totalDelivered;

  double get openRate => totalSent == 0 ? 0 : totalOpened / totalSent;
}
