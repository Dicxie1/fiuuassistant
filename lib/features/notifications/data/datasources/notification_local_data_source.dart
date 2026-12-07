import '../../domain/entities/notification_message.dart';

abstract class NotificationLocalDataSource {
  Future<void> initialize({
    required void Function(NotificationMessage message) onNotificationTap,
  });

  Future<void> show(NotificationMessage message);

  void dispose();
}
