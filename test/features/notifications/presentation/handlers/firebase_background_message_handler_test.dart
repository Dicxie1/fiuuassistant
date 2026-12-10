import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_delivery_failure_reason.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_open_source.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_type.dart';
import 'package:fiuuassistant/features/notifications/domain/repository/notification_metrics_repository.dart';
import 'package:fiuuassistant/features/notifications/domain/usecases/record_notification_delivery.dart';
import 'package:fiuuassistant/features/notifications/presentation/handlers/firebase_background_message_handler.dart';

class _SpyBackgroundMetricsRepository implements NotificationMetricsRepository {
  final List<({String id, String platform})> deliveries = [];

  @override
  Future<void> recordDelivery({
    required String notificationId,
    required String platform,
  }) async {
    deliveries.add((id: notificationId, platform: platform));
  }

  @override
  Future<void> recordDeliveryFailure({
    required String notificationId,
    required String platform,
    required NotificationDeliveryFailureReason reason,
    String? failureReason,
  }) async {}

  @override
  Future<void> recordOpen({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  }) async {}
}

void main() {
  test(
    'processBackgroundNotificationDelivery records delivery from data.notificationId',
    () async {
      final repo = _SpyBackgroundMetricsRepository();
      final useCase = RecordNotificationDelivery(repo);

      await processBackgroundNotificationDelivery(
        message: const RemoteMessage(
          data: {
            'notificationId':
                '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
            'type': 'mood_reminder',
          },
        ),
        platform: 'android',
        recordDelivery: useCase,
      );

      expect(repo.deliveries, [
        (
          id: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          platform: 'android',
        ),
      ]);
    },
  );

  test(
    'processBackgroundNotificationDelivery skips messages without notification ID',
    () async {
      final repo = _SpyBackgroundMetricsRepository();
      final useCase = RecordNotificationDelivery(repo);

      await processBackgroundNotificationDelivery(
        message: const RemoteMessage(data: {'type': 'mood_reminder'}),
        platform: 'ios',
        recordDelivery: useCase,
      );

      expect(repo.deliveries, isEmpty);
    },
  );
}
