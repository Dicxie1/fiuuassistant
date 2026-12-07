import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../../domain/entities/notification_message.dart';
import '../../domain/enums/notification_permission_status.dart';
import '../models/notification_message_model.dart';
import 'notification_messaging_data_source.dart';

class FirebaseNotificationMessagingDataSource
    implements NotificationMessagingDataSource {
  final FirebaseMessaging _messaging;

  FirebaseNotificationMessagingDataSource({FirebaseMessaging? messaging})
    : _messaging = messaging ?? FirebaseMessaging.instance;

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return _mapPermissionStatus(settings.authorizationStatus);
  }

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    final settings = await _messaging.getNotificationSettings();
    return _mapPermissionStatus(settings.authorizationStatus);
  }

  @override
  Future<String?> getToken() {
    if (!kIsWeb) return _messaging.getToken();

    final vapidKey = dotenv.env['FIREBASE_WEB_VAPID_KEY']?.trim();
    if (vapidKey == null || vapidKey.isEmpty) {
      throw StateError(
        'Configura FIREBASE_WEB_VAPID_KEY en el archivo env para habilitar '
        'notificaciones web.',
      );
    }

    return _messaging.getToken(
      vapidKey: vapidKey,
      serviceWorkerScriptPath: 'firebase-messaging-sw.js',
    );
  }

  @override
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  @override
  Stream<NotificationMessage> get onForegroundMessage => FirebaseMessaging
      .onMessage
      .map(NotificationMessageModel.fromRemoteMessage);

  @override
  Stream<NotificationMessage> get onMessageOpenedApp => FirebaseMessaging
      .onMessageOpenedApp
      .map(NotificationMessageModel.fromRemoteMessage);

  @override
  Future<NotificationMessage?> getInitialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null
        ? null
        : NotificationMessageModel.fromRemoteMessage(message);
  }

  @override
  String get platform {
    if (kIsWeb) return 'web';

    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }

  NotificationPermissionStatus _mapPermissionStatus(
    AuthorizationStatus status,
  ) {
    return switch (status) {
      AuthorizationStatus.notDetermined =>
        NotificationPermissionStatus.notDetermined,
      AuthorizationStatus.denied => NotificationPermissionStatus.denied,
      AuthorizationStatus.deniedPermanently =>
        NotificationPermissionStatus.deniedPermanently,
      AuthorizationStatus.provisional =>
        NotificationPermissionStatus.provisional,
      AuthorizationStatus.authorized => NotificationPermissionStatus.authorized,
    };
  }
}
