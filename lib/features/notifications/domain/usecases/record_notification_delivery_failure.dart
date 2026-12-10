import '../enums/notification_delivery_failure_reason.dart';
import '../repository/notification_metrics_repository.dart';

/// Use case para registrar que el cliente fallo al procesar o mostrar una notificacion.
///
/// Estado del job: 'accepted' / 'delivered' -> 'delivery_failed'.
class RecordNotificationDeliveryFailure {
  const RecordNotificationDeliveryFailure(this._repository);

  final NotificationMetricsRepository _repository;

  Future<void> call({
    required String notificationId,
    required String platform,
    required NotificationDeliveryFailureReason reason,
    String? failureReason,
  }) {
    return _repository.recordDeliveryFailure(
      notificationId: notificationId,
      platform: platform,
      reason: reason,
      failureReason: failureReason,
    );
  }
}
