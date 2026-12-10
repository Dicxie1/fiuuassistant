import '../repository/notification_metrics_repository.dart';

/// Use case para registrar que el dispositivo RECIBIO la notificacion.
/// Esto confirma que FCM no solo acepto el envio, sino que el dispositivo
/// efectivamente recibio el mensaje.
///
/// Estado del job: 'accepted' -> 'delivered'
class RecordNotificationDelivery {
  const RecordNotificationDelivery(this._repository);

  final NotificationMetricsRepository _repository;

  /// Registra la recepcion de una notificacion en el dispositivo.
  ///
  /// [notificationId]: ID unico del notification job (SHA-256 generado por backend)
  /// [platform]: Plataforma donde se recibio (web, android, ios, etc.)
  ///
  /// Devuelve un Future que completa cuando la operacion se registra en el backend.
  /// Si el notificationId no es valido (no es SHA-256 de 64 caracteres), no hace nada.
  Future<void> call({
    required String notificationId,
    required String platform,
  }) {
    return _repository.recordDelivery(
      notificationId: notificationId,
      platform: platform,
    );
  }
}
