import '../../domain/entities/notification_metrics.dart';
import '../../domain/repository/notification_metrics_query_repository.dart';
import '../datasources/notification_metrics_remote_data_source.dart';
import '../models/notification_metrics_model.dart';

class NotificationMetricsQueryRepositoryImpl
    implements NotificationMetricsQueryRepository {
  const NotificationMetricsQueryRepositoryImpl({
    required NotificationMetricsRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  final NotificationMetricsRemoteDataSource _remoteDataSource;

  @override
  Future<NotificationMetrics> getMetrics({required int days}) async {
    final data = await _remoteDataSource.getMetrics(days: days);
    return NotificationMetricsModel.fromMap(data);
  }
}
