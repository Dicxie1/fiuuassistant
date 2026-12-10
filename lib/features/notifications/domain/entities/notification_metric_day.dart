class NotificationMetricDay {
  const NotificationMetricDay({
    required this.localDate,
    required this.sentCount,
    required this.openCount,
    required this.failedCount,
    required this.retryableCount,
  });

  final String localDate;
  final int sentCount;
  final int openCount;
  final int failedCount;
  final int retryableCount;
}
