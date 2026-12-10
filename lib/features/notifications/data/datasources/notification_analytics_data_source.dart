import '../../domain/enums/notification_open_source.dart';
import '../../domain/enums/notification_type.dart';

abstract interface class NotificationAnalyticsDataSource {
  Future<void> logNotificationOpened({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  });
}