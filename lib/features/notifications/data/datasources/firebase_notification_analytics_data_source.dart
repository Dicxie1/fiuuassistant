import 'package:firebase_analytics/firebase_analytics.dart';

import '../../domain/enums/notification_open_source.dart';
import '../../domain/enums/notification_type.dart';
import 'notification_analytics_data_source.dart';

class FirebaseNotificationAnalyticsDataSource
    implements NotificationAnalyticsDataSource {
  FirebaseNotificationAnalyticsDataSource({
    required FirebaseAnalytics analytics,
  }) : _analytics = analytics;

  final FirebaseAnalytics _analytics;

  @override
  Future<void> logNotificationOpened({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  }) {
    return _analytics.logEvent(
      name: 'app_notification_opened',
      parameters: {
        'notification_id': notificationId,
        'notification_type': type.value,
        'open_source': source.value,
        'platform': platform,
      },
    );
  }
}