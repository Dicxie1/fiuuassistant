import '../../domain/enums/notification_delivery_failure_reason.dart';
import '../../domain/enums/notification_open_source.dart';
import '../../domain/enums/notification_type.dart';
import '../../domain/repository/notification_metrics_repository.dart';
import '../datasources/notification_analytics_data_source.dart';
import '../datasources/notification_open_remote_data_source.dart';

/// Implementacion del repositorio de metricas de notificaciones.
///
/// Combina el registro remoto (Firebase Cloud Functions) y local (Analytics)
/// para proporcionar una solucion completa de tracking.
class NotificationMetricsRepositoryImpl
    implements NotificationMetricsRepository {
  const NotificationMetricsRepositoryImpl({
    required NotificationAnalyticsDataSource analyticsDataSource,
    required NotificationOpenRemoteDataSource remoteDataSource,
  }) : _analyticsDataSource = analyticsDataSource,
       _remoteDataSource = remoteDataSource;

  final NotificationAnalyticsDataSource _analyticsDataSource;
  final NotificationOpenRemoteDataSource _remoteDataSource;

  @override
  Future<void> recordDelivery({
    required String notificationId,
    required String platform,
  }) async {
    if (notificationId.trim().isEmpty) return;

    // Registrar en el backend para actualizar el estado del job
    await _remoteDataSource.recordDelivery(
      notificationId: notificationId,
      platform: platform,
    );

    // Opcional: Registrar en Analytics para metricas
    // (Por ahora solo registramos apertura en Analytics)
  }

  @override
  Future<void> recordDeliveryFailure({
    required String notificationId,
    required String platform,
    required NotificationDeliveryFailureReason reason,
    String? failureReason,
  }) async {
    if (notificationId.trim().isEmpty) return;

    await _remoteDataSource.recordDeliveryFailure(
      notificationId: notificationId,
      platform: platform,
      reason: reason,
      failureReason: failureReason,
    );
  }

  @override
  Future<void> recordOpen({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  }) async {
    if (notificationId.trim().isEmpty) return;

    await Future.wait<void>([
      // Registrar en Analytics para metricas de usuario
      _analyticsDataSource.logNotificationOpened(
        notificationId: notificationId,
        type: type,
        source: source,
        platform: platform,
      ),
      // Registrar en el backend para actualizar estado del job
      _remoteDataSource.recordOpen(
        notificationId: notificationId,
        source: source,
        platform: platform,
      ),
    ], eagerError: false);
  }
}
