import '../../domain/entities/notification_message.dart';
import '../../domain/enums/notification_permission_status.dart';

abstract class NotificationMessagingDataSource {
  Future<NotificationPermissionStatus> requestPermission();

  Future<NotificationPermissionStatus> getPermissionStatus();

  Future<String?> getToken();

  Stream<String> get onTokenRefresh;

  Stream<NotificationMessage> get onForegroundMessage;

  Stream<NotificationMessage> get onMessageOpenedApp;

  Future<NotificationMessage?> getInitialMessage();

  String get platform;
}
