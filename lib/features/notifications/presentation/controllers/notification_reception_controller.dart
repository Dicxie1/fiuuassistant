import 'dart:async';
import 'dart:developer' as developer;

import '../../data/datasources/notification_local_data_source.dart';
import '../../data/datasources/notification_messaging_data_source.dart';
import '../../domain/entities/notification_message.dart';
import '../../domain/enums/notification_delivery_failure_reason.dart';
import '../../domain/enums/notification_open_source.dart';
import '../../domain/usecases/record_notification_delivery.dart';
import '../../domain/usecases/record_notification_delivery_failure.dart';
import '../../domain/usecases/record_notification_open.dart';

/// Controlador que maneja la recepcion y procesamiento de notificaciones.
///
/// Responsabilidades:
/// - Escuchar notificaciones en foreground
/// - Escuchar notificaciones abiertas desde background/terminated
/// - Mostrar notificaciones locales
/// - Registrar eventos de recepcion y apertura en el backend
/// - Manejar la navegacion cuando el usuario interactua con una notificacion
class NotificationReceptionController {
  NotificationReceptionController({
    required NotificationMessagingDataSource messagingDataSource,
    required NotificationLocalDataSource localDataSource,
    required RecordNotificationOpen recordNotificationOpen,
    required RecordNotificationDelivery recordNotificationDelivery,
    required RecordNotificationDeliveryFailure recordNotificationDeliveryFailure,
  }) : _messagingDataSource = messagingDataSource,
       _localDataSource = localDataSource,
       _recordNotificationOpen = recordNotificationOpen,
       _recordNotificationDelivery = recordNotificationDelivery,
       _recordNotificationDeliveryFailure = recordNotificationDeliveryFailure;

  final NotificationMessagingDataSource _messagingDataSource;
  final NotificationLocalDataSource _localDataSource;
  final RecordNotificationOpen _recordNotificationOpen;
  final RecordNotificationDelivery _recordNotificationDelivery;
  final RecordNotificationDeliveryFailure _recordNotificationDeliveryFailure;

  StreamSubscription<NotificationMessage>? _foregroundSubscription;
  StreamSubscription<NotificationMessage>? _openedSubscription;
  final Set<String> _handledNotificationIds = <String>{};
  final Map<String, NotificationMessage> _pendingForegroundMessages =
      <String, NotificationMessage>{};

  bool _started = false;
  bool _localNotificationsReady = false;
  bool _navigationReady = false;
  NotificationMessage? _pendingInteraction;
  void Function(NotificationMessage message)? _onInteraction;

  /// Inicia el controlador y comienza a escuchar notificaciones.
  Future<void> start() async {
    if (_started) return;
    _started = true;

    // Escuchar notificaciones en foreground (app abierta)
    _foregroundSubscription = _messagingDataSource.onForegroundMessage.listen(
      (message) => unawaited(_handleForegroundMessage(message)),
      onError: (Object error, StackTrace stackTrace) {
        _logError(
          'Error recibiendo una notificacion en primer plano.',
          error,
          stackTrace,
        );
      },
    );

    // Escuchar notificaciones abiertas desde background
    _openedSubscription = _messagingDataSource.onMessageOpenedApp.listen(
      (message) => _handleInteraction(
        message,
        source: NotificationOpenSource.remoteBackground,
      ),
      onError: (Object error, StackTrace stackTrace) {
        _logError(
          'Error procesando la apertura de una notificacion.',
          error,
          stackTrace,
        );
      },
    );

    try {
      await _localDataSource.initialize(
        onNotificationTap: (message) => _handleInteraction(
          message,
          source: NotificationOpenSource.localNotification,
        ),
      );
    } catch (error, stackTrace) {
      _logError(
        'No se pudieron inicializar las notificaciones locales.',
        error,
        stackTrace,
      );
    } finally {
      _localNotificationsReady = true;
      // Procesar mensajes pendientes
      for (final entry in _pendingForegroundMessages.entries) {
        unawaited(_showForegroundNotification(entry.value));
      }
      _pendingForegroundMessages.clear();
    }

    // Verificar si la app fue abierta desde una notificacion
    NotificationMessage? remoteLaunchMessage;
    try {
      remoteLaunchMessage = await _messagingDataSource.getInitialMessage();
    } catch (error, stackTrace) {
      _logError(
        'No se pudo leer la notificacion de inicio.',
        error,
        stackTrace,
      );
    }

    if (remoteLaunchMessage != null) {
      _handleInteraction(
        remoteLaunchMessage,
        source: NotificationOpenSource.remoteTerminated,
      );
    }
  }

  /// Establece el handler de navegacion para cuando el usuario interactua
  /// con una notificacion.
  void setNavigationHandler(
    void Function(NotificationMessage message) onInteraction,
  ) {
    _onInteraction = onInteraction;
    _navigationReady = true;

    final pendingInteraction = _pendingInteraction;
    _pendingInteraction = null;
    if (pendingInteraction != null) onInteraction(pendingInteraction);
  }

  /// Elimina el handler de navegacion.
  void clearNavigationHandler() {
    _onInteraction = null;
    _navigationReady = false;
  }

  /// Libera los recursos del controlador.
  Future<void> dispose() async {
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _foregroundSubscription = null;
    _openedSubscription = null;
    _localDataSource.dispose();
  }

  /// Maneja una notificacion recibida en foreground.
  Future<void> _handleForegroundMessage(NotificationMessage message) async {
    // Registrar recepcion en el backend (el dispositivo recibio la notificacion)
    final notificationId = message.id?.trim();
    if (notificationId != null && notificationId.isNotEmpty) {
      unawaited(
        _recordDelivery(message: message, notificationId: notificationId),
      );
    }

    await _showForegroundNotification(message);
  }

  /// Muestra una notificacion local al usuario.
  Future<void> _showForegroundNotification(NotificationMessage message) async {
    if (!_localNotificationsReady) {
      // Guardar para procesar cuando las notificaciones locales esten listas
      _pendingForegroundMessages[message.id ?? ''] = message;
      return;
    }

    if (!message.hasDisplayContent) {
      developer.log(
        'Notificacion en primer plano sin titulo ni cuerpo; no se mostrara.',
        name: 'NotificationReceptionController',
      );
      return;
    }

    try {
      await _localDataSource.show(message);
    } catch (error, stackTrace) {
      _logError(
        'No se pudo mostrar la notificacion recibida.',
        error,
        stackTrace,
      );
      final notificationId = message.id?.trim();
      if (notificationId != null && notificationId.isNotEmpty) {
        unawaited(
          _recordDeliveryFailure(
            notificationId: notificationId,
            reason: NotificationDeliveryFailureReason.localDisplayFailed,
            failureReason: error.runtimeType.toString(),
          ),
        );
      }
    }
  }

  /// Maneja la interaccion del usuario con una notificacion.
  void _handleInteraction(
    NotificationMessage message, {
    required NotificationOpenSource source,
  }) {
    final notificationId = message.id?.trim();
    
    // Evitar procesar duplicados
    if (notificationId != null &&
        notificationId.isNotEmpty &&
        !_handledNotificationIds.add(notificationId)) {
      return;
    }

    // Registrar apertura en el backend (el usuario interactuo)
    if (notificationId != null && notificationId.isNotEmpty) {
      unawaited(
        _recordOpenEvent(
          message: message,
          notificationId: notificationId,
          source: source,
        ),
      );
    }

    // Limitar el tamaño del set de IDs procesados
    if (_handledNotificationIds.length > 100) {
      _handledNotificationIds.remove(_handledNotificationIds.first);
    }

    // Manejar navegacion si hay un handler configurado
    if (!_navigationReady || _onInteraction == null) {
      _pendingInteraction = message;
      return;
    }
    _onInteraction!(message);
  }

  /// Registra la recepcion de una notificacion en el dispositivo.
  Future<void> _recordDelivery({
    required NotificationMessage message,
    required String notificationId,
  }) async {
    try {
      await _recordNotificationDelivery.call(
        notificationId: notificationId,
        platform: _messagingDataSource.platform,
      );
    } catch (error, stackTrace) {
      _logError(
        'No se pudo registrar la recepcion de la notificacion.',
        error,
        stackTrace,
      );
    }
  }

  /// Registra el fallo al procesar o mostrar una notificacion en el dispositivo.
  Future<void> _recordDeliveryFailure({
    required String notificationId,
    required NotificationDeliveryFailureReason reason,
    String? failureReason,
  }) async {
    try {
      await _recordNotificationDeliveryFailure.call(
        notificationId: notificationId,
        platform: _messagingDataSource.platform,
        reason: reason,
        failureReason: failureReason,
      );
    } catch (error, stackTrace) {
      _logError(
        'No se pudo registrar el fallo de entrega de la notificacion.',
        error,
        stackTrace,
      );
    }
  }

  /// Registra la apertura de una notificacion por el usuario.
  Future<void> _recordOpenEvent({
    required NotificationMessage message,
    required String notificationId,
    required NotificationOpenSource source,
  }) async {
    try {
      await _recordNotificationOpen.call(
        notificationId: notificationId,
        type: message.type,
        source: source,
        platform: _messagingDataSource.platform,
      );
    } catch (error, stackTrace) {
      _logError(
        'No se pudo registrar la apertura de la notificacion.',
        error,
        stackTrace,
      );
    }
  }

  void _logError(String message, Object error, StackTrace stackTrace) {
    developer.log(
      message,
      name: 'NotificationReceptionController',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
