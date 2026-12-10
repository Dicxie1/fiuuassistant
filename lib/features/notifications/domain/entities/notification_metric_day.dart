class NotificationMetricDay {
  const NotificationMetricDay({
    required this.localDate,
    required this.sentCount,
    this.deliveredCount = 0,
    required this.openCount,
    required this.failedCount,
    required this.retryableCount,
    this.timeoutCount = 0,
  });

  final String localDate;
  final int sentCount;
  final int deliveredCount;
  final int openCount;
  final int failedCount;
  final int retryableCount;
  final int timeoutCount;
}
