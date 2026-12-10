import 'package:cloud_functions/cloud_functions.dart';

import '../../domain/enums/notification_delivery_failure_reason.dart';
import '../../domain/enums/notification_open_source.dart';
import 'notification_open_remote_data_source.dart';

/// Implementacion de [NotificationOpenRemoteDataSource] usando Firebase Cloud Functions.
///
/// Registra eventos de notificaciones llamando a las Cloud Functions correspondientes:
/// - recordNotificationDelivery: Para confirmar recepcion en el dispositivo
/// - recordNotificationDeliveryFailure: Para reportar fallos al mostrar o procesar
/// - recordNotificationOpen: Para confirmar apertura/interaccion del usuario
class FirebaseNotificationOpenRemoteDataSource
    implements NotificationOpenRemoteDataSource {
  FirebaseNotificationOpenRemoteDataSource({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  static final RegExp _sha256Pattern = RegExp(r'^[a-f0-9]{64}$');

  bool _isBackendJobId(String notificationId) =>
      _sha256Pattern.hasMatch(notificationId);

  @override
  Future<void> recordDelivery({
    required String notificationId,
    required String platform,
  }) async {
    // Solo los trabajos del backend tienen un ID SHA-256 valido.
    // Otros mensajes FCM pueden ignorarse.
    if (!_isBackendJobId(notificationId)) return;

    final callable = _functions.httpsCallable('recordNotificationDelivery');

    await callable.call({
      'notificationId': notificationId,
      'platform': platform,
    });
  }

  @override
  Future<void> recordDeliveryFailure({
    required String notificationId,
    required String platform,
    required NotificationDeliveryFailureReason reason,
    String? failureReason,
  }) async {
    if (!_isBackendJobId(notificationId)) return;

    final callable = _functions.httpsCallable(
      'recordNotificationDeliveryFailure',
    );
    final sanitizedDetail = failureReason?.trim();

    await callable.call({
      'notificationId': notificationId,
      'platform': platform,
      'reasonCode': reason.value,
      if (sanitizedDetail != null && sanitizedDetail.isNotEmpty)
        'failureReason': sanitizedDetail.length > 120
            ? sanitizedDetail.substring(0, 120)
            : sanitizedDetail,
    });
  }

  @override
  Future<void> recordOpen({
    required String notificationId,
    required NotificationOpenSource source,
    required String platform,
  }) async {
    // Solo los trabajos del backend tienen un ID SHA-256 valido. Otros
    // mensajes FCM pueden registrarse en Analytics, pero no tienen un
    // documento notification_jobs que el servidor pueda validar.
    if (!_isBackendJobId(notificationId)) return;

    final callable = _functions.httpsCallable('recordNotificationOpen');

    await callable.call({
      'notificationId': notificationId,
      'source': source.value,
      'platform': platform,
    });
  }
}
