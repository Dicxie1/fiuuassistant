import '../../domain/enums/notification_delivery_failure_reason.dart';
import '../../domain/enums/notification_open_source.dart';

/// Interface para el datasource remoto que registra eventos de notificaciones.
///
/// Implementaciones:
/// - [FirebaseNotificationOpenRemoteDataSource]: Usa Cloud Functions para registrar eventos
abstract interface class NotificationOpenRemoteDataSource {
  /// Registra que el dispositivo RECIBIO la notificacion.
  /// Esto actualiza el estado del job de 'accepted' -> 'delivered'.
  ///
  /// [notificationId]: ID unico del notification job
  /// [platform]: Plataforma donde se recibio la notificacion
  Future<void> recordDelivery({
    required String notificationId,
    required String platform,
  });

  /// Registra que el dispositivo FALLO al procesar o mostrar la notificacion.
  /// Esto actualiza el estado del job de 'accepted' o 'delivered' -> 'delivery_failed'.
  Future<void> recordDeliveryFailure({
    required String notificationId,
    required String platform,
    required NotificationDeliveryFailureReason reason,
    String? failureReason,
  });

  /// Registra que el usuario INTERACTUO con la notificacion (la abrio).
  /// Esto actualiza el estado del job de 'delivered' -> 'displayed' o 'accepted' -> 'displayed'.
  ///
  /// [notificationId]: ID unico del notification job
  /// [source]: Origen de la apertura (background, terminated, local_notification)
  /// [platform]: Plataforma donde se abrio la notificacion
  Future<void> recordOpen({
    required String notificationId,
    required NotificationOpenSource source,
    required String platform,
  });
}
