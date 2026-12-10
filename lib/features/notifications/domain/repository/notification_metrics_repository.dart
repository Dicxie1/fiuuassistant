import '../enums/notification_delivery_failure_reason.dart';
import '../enums/notification_open_source.dart';
import '../enums/notification_type.dart';

/// Repositorio para manejar metricas y eventos de notificaciones.
///
/// Este repositorio proporciona metodos para:
/// - Registrar la recepcion de notificaciones en el dispositivo
/// - Registrar fallos al procesar o mostrar notificaciones en el dispositivo
/// - Registrar la apertura/interaccion del usuario con notificaciones
/// - Consultar metricas de notificaciones
abstract class NotificationMetricsRepository {
  /// Registra que el dispositivo RECIBIO la notificacion.
  ///
  /// Esto confirma que FCM no solo acepto el envio, sino que el dispositivo
  /// efectivamente recibio el mensaje.
  ///
  /// [notificationId]: ID unico del notification job
  /// [platform]: Plataforma donde se recibio la notificacion
  Future<void> recordDelivery({
    required String notificationId,
    required String platform,
  });

  /// Registra que el dispositivo FALLO al procesar o mostrar la notificacion.
  ///
  /// [notificationId]: ID unico del notification job
  /// [platform]: Plataforma donde ocurrio el fallo
  /// [reason]: Motivo normalizado del fallo
  /// [failureReason]: Detalle tecnico acotado del fallo
  Future<void> recordDeliveryFailure({
    required String notificationId,
    required String platform,
    required NotificationDeliveryFailureReason reason,
    String? failureReason,
  });

  /// Registra que el usuario INTERACTUO con la notificacion.
  ///
  /// [notificationId]: ID unico del notification job
  /// [type]: Tipo de notificacion
  /// [source]: Origen de la apertura
  /// [platform]: Plataforma donde se abrio la notificacion
  Future<void> recordOpen({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  });
}
