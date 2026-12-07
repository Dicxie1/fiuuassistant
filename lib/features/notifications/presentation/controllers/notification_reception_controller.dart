import 'dart:async';
import 'dart:developer' as developer;

import '../../data/datasources/notification_local_data_source.dart';
import '../../data/datasources/notification_messaging_data_source.dart';
import '../../domain/entities/notification_message.dart';

class NotificationReceptionController {
  NotificationReceptionController({
    required NotificationMessagingDataSource messagingDataSource,
    required NotificationLocalDataSource localDataSource,
  }) : _messagingDataSource = messagingDataSource,
       _localDataSource = localDataSource;

  final NotificationMessagingDataSource _messagingDataSource;
  final NotificationLocalDataSource _localDataSource;
  StreamSubscription<NotificationMessage>? _foregroundSubscription;
  StreamSubscription<NotificationMessage>? _openedSubscription;
  final Set<String> _handledNotificationIds = <String>{};
  final List<NotificationMessage> _pendingForegroundMessages =
      <NotificationMessage>[];

  bool _started = false;
  bool _localNotificationsReady = false;
  bool _navigationReady = false;
  NotificationMessage? _pendingInteraction;
  void Function(NotificationMessage message)? _onInteraction;

  Future<void> start() async {
    if (_started) return;
    _started = true;

    _foregroundSubscription = _messagingDataSource.onForegroundMessage.listen(
      (message) => unawaited(_showForegroundNotification(message)),
      onError: (Object error, StackTrace stackTrace) {
        _logError(
          'Error recibiendo una notificación en primer plano.',
          error,
          stackTrace,
        );
      },
    );
    _openedSubscription = _messagingDataSource.onMessageOpenedApp.listen(
      _handleInteraction,
      onError: (Object error, StackTrace stackTrace) {
        _logError(
          'Error procesando la apertura de una notificación.',
          error,
          stackTrace,
        );
      },
    );

    try {
      await _localDataSource.initialize(onNotificationTap: _handleInteraction);
    } catch (error, stackTrace) {
      _logError(
        'No se pudieron inicializar las notificaciones locales.',
        error,
        stackTrace,
      );
    } finally {
      _localNotificationsReady = true;
      for (final message in _pendingForegroundMessages) {
        unawaited(_showForegroundNotification(message));
      }
      _pendingForegroundMessages.clear();
    }

    NotificationMessage? remoteLaunchMessage;
    try {
      remoteLaunchMessage = await _messagingDataSource.getInitialMessage();
    } catch (error, stackTrace) {
      _logError(
        'No se pudo leer la notificación de inicio.',
        error,
        stackTrace,
      );
    }

    if (remoteLaunchMessage != null) _handleInteraction(remoteLaunchMessage);
  }

  void setNavigationHandler(
    void Function(NotificationMessage message) onInteraction,
  ) {
    _onInteraction = onInteraction;
    _navigationReady = true;

    final pendingInteraction = _pendingInteraction;
    _pendingInteraction = null;
    if (pendingInteraction != null) onInteraction(pendingInteraction);
  }

  void clearNavigationHandler() {
    _onInteraction = null;
    _navigationReady = false;
  }

  Future<void> dispose() async {
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _foregroundSubscription = null;
    _openedSubscription = null;
    _localDataSource.dispose();
  }

  Future<void> _showForegroundNotification(NotificationMessage message) async {
    if (!_localNotificationsReady) {
      if (_pendingForegroundMessages.length == 10) {
        _pendingForegroundMessages.removeAt(0);
      }
      _pendingForegroundMessages.add(message);
      return;
    }

    if (!message.hasDisplayContent) {
      developer.log(
        'Notificación en primer plano sin título ni cuerpo; no se mostrará.',
        name: 'NotificationReceptionController',
      );
      return;
    }

    try {
      await _localDataSource.show(message);
    } catch (error, stackTrace) {
      _logError(
        'No se pudo mostrar la notificación recibida.',
        error,
        stackTrace,
      );
    }
  }

  void _handleInteraction(NotificationMessage message) {
    final notificationId = message.id;
    if (notificationId != null &&
        !_handledNotificationIds.add(notificationId)) {
      return;
    }

    // Limita el registro para que no crezca durante sesiones largas.
    if (_handledNotificationIds.length > 100) {
      _handledNotificationIds.remove(_handledNotificationIds.first);
    }

    if (!_navigationReady || _onInteraction == null) {
      // Conserva la última interacción: es la acción más reciente del usuario.
      _pendingInteraction = message;
      return;
    }

    _onInteraction!(message);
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
