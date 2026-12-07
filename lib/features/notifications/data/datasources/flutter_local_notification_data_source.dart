import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../../core/notifications/local_notification_coordinator.dart';
import '../../domain/entities/notification_message.dart';
import '../models/notification_message_model.dart';
import 'notification_local_data_source.dart';

class FlutterLocalNotificationDataSource
    implements NotificationLocalDataSource {
  FlutterLocalNotificationDataSource({
    LocalNotificationCoordinator? coordinator,
  }) : _coordinator = coordinator ?? LocalNotificationCoordinator.instance;

  static const String _channelId = 'fiuu_assistant_notifications';
  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
        _channelId,
        'Fiuu Assistant',
        description: 'Recordatorios y recomendaciones de Fiuu Assistant.',
        importance: Importance.high,
      );

  final LocalNotificationCoordinator _coordinator;
  void Function(NotificationMessage message)? _onNotificationTap;
  bool _initialized = false;
  bool _supported = true;
  int _fallbackNotificationId = 0;

  @override
  Future<void> initialize({
    required void Function(NotificationMessage message) onNotificationTap,
  }) async {
    if (_initialized) return;

    _onNotificationTap = onNotificationTap;
    _coordinator.registerNotificationTapHandler(_handleNotificationResponse);
    _supported = await _coordinator.initialize();
    if (!_supported) {
      _supported = false;
      _initialized = true;
      return;
    }

    await _coordinator.createAndroidChannel(_androidChannel);

    _initialized = true;
  }

  @override
  Future<void> show(NotificationMessage message) async {
    if (!_initialized || !_supported || !message.hasDisplayContent) return;

    final title = message.title?.trim();
    final body = message.body?.trim();
    await _coordinator.plugin.show(
      id: _notificationId(message.id),
      title: title?.isEmpty ?? true ? null : title,
      body: body?.isEmpty ?? true ? null : body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Fiuu Assistant',
          channelDescription:
              'Recordatorios y recomendaciones de Fiuu Assistant.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
        macOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
        web: WebNotificationDetails(),
      ),
      payload: NotificationMessageModel(
        id: message.id,
        type: message.type,
      ).toLocalPayload(),
    );
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final message = NotificationMessageModel.fromLocalPayload(response.payload);
    if (message != null) _onNotificationTap?.call(message);
  }

  @override
  void dispose() {
    _coordinator.unregisterNotificationTapHandler();
    _onNotificationTap = null;
    _initialized = false;
  }

  int _notificationId(String? id) {
    if (id == null) return _fallbackNotificationId++;
    return id.hashCode & 0x7fffffff;
  }
}
