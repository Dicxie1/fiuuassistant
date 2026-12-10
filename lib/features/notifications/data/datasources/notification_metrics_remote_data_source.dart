abstract interface class NotificationMetricsRemoteDataSource {
  Future<Map<String, dynamic>> getMetrics({required int days});
}
