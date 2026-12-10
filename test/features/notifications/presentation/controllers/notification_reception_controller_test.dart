import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fiuuassistant/features/notifications/data/datasources/notification_local_data_source.dart';
import 'package:fiuuassistant/features/notifications/data/datasources/notification_messaging_data_source.dart';
import 'package:fiuuassistant/features/notifications/domain/entities/notification_message.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_delivery_failure_reason.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_open_source.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_permission_status.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_type.dart';
import 'package:fiuuassistant/features/notifications/domain/repository/notification_metrics_repository.dart';
import 'package:fiuuassistant/features/notifications/domain/usecases/record_notification_delivery.dart';
import 'package:fiuuassistant/features/notifications/domain/usecases/record_notification_delivery_failure.dart';
import 'package:fiuuassistant/features/notifications/domain/usecases/record_notification_open.dart';
import 'package:fiuuassistant/features/notifications/presentation/controllers/notification_reception_controller.dart';

class _FakeMessagingDataSource implements NotificationMessagingDataSource {
  final StreamController<NotificationMessage> foregroundController =
      StreamController<NotificationMessage>.broadcast();
  final StreamController<NotificationMessage> openedController =
      StreamController<NotificationMessage>.broadcast();
  NotificationMessage? initialMessage;

  @override
  String get platform => 'android';

  @override
  Stream<NotificationMessage> get onForegroundMessage =>
      foregroundController.stream;

  @override
  Stream<NotificationMessage> get onMessageOpenedApp => openedController.stream;

  @override
  Future<NotificationMessage?> getInitialMessage() async => initialMessage;

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      NotificationPermissionStatus.authorized;

  @override
  Future<String?> getToken() async => 'fake-token';

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Future<NotificationPermissionStatus> requestPermission() async =>
      NotificationPermissionStatus.authorized;

  Future<void> close() async {
    await foregroundController.close();
    await openedController.close();
  }
}

class _FakeLocalDataSource implements NotificationLocalDataSource {
  void Function(NotificationMessage message)? onTap;
  final List<NotificationMessage> shownMessages = [];
  Object? showError;

  @override
  Future<void> initialize({
    required void Function(NotificationMessage message) onNotificationTap,
  }) async {
    onTap = onNotificationTap;
  }

  @override
  Future<void> show(NotificationMessage message) async {
    if (showError != null) throw showError!;
    shownMessages.add(message);
  }

  @override
  void dispose() {}
}

class _SpyMetricsRepository implements NotificationMetricsRepository {
  final List<({String id, String platform})> deliveries = [];
  final List<
    ({
      String id,
      String platform,
      NotificationDeliveryFailureReason reason,
      String? failureReason,
    })
  >
  failures = [];
  final List<
    ({
      String id,
      NotificationType type,
      NotificationOpenSource source,
      String platform,
    })
  >
  opens = [];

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
  }) async {
    failures.add((
      id: notificationId,
      platform: platform,
      reason: reason,
      failureReason: failureReason,
    ));
  }

  @override
  Future<void> recordOpen({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  }) async {
    opens.add((id: notificationId, type: type, source: source, platform: platform));
  }
}

void main() {
  late _FakeMessagingDataSource messaging;
  late _FakeLocalDataSource local;
  late _SpyMetricsRepository metrics;
  late NotificationReceptionController controller;

  setUp(() {
    messaging = _FakeMessagingDataSource();
    local = _FakeLocalDataSource();
    metrics = _SpyMetricsRepository();
    controller = NotificationReceptionController(
      messagingDataSource: messaging,
      localDataSource: local,
      recordNotificationOpen: RecordNotificationOpen(metrics),
      recordNotificationDelivery: RecordNotificationDelivery(metrics),
      recordNotificationDeliveryFailure: RecordNotificationDeliveryFailure(
        metrics,
      ),
    );
  });

  tearDown(() async {
    await controller.dispose();
    await messaging.close();
  });

  test(
    'foreground message records delivery and shows local notification',
    () async {
      await controller.start();

      const msg = NotificationMessage(
        id: 'notif-1',
        type: NotificationType.moodReminder,
        title: 'Hola',
        body: 'Registra tu emoción',
      );
      messaging.foregroundController.add(msg);
      await pumpEventQueue();

      expect(metrics.deliveries, [(id: 'notif-1', platform: 'android')]);
      expect(metrics.failures, isEmpty);
      expect(local.shownMessages, [msg]);
    },
  );

  test(
    'foreground display error reports delivery_failed with reason',
    () async {
      local.showError = StateError('local_plugin_error');
      await controller.start();

      const msg = NotificationMessage(
        id: 'notif-fail',
        type: NotificationType.missionReminder,
        title: 'Misiones',
        body: 'Tienes misiones pendientes',
      );
      messaging.foregroundController.add(msg);
      await pumpEventQueue();

      expect(metrics.deliveries, [(id: 'notif-fail', platform: 'android')]);
      expect(metrics.failures, [
        (
          id: 'notif-fail',
          platform: 'android',
          reason: NotificationDeliveryFailureReason.localDisplayFailed,
          failureReason: 'StateError',
        ),
      ]);
    },
  );

  test(
    'interaction records open once per ID and defers navigation until ready',
    () async {
      await controller.start();

      const msg = NotificationMessage(
        id: 'notif-open',
        type: NotificationType.wellnessRecommendation,
        title: 'Bienestar',
        body: 'Tómate una pausa',
      );
      messaging.openedController.add(msg);
      messaging.openedController.add(msg);
      await pumpEventQueue();

      expect(metrics.opens, [
        (
          id: 'notif-open',
          type: NotificationType.wellnessRecommendation,
          source: NotificationOpenSource.remoteBackground,
          platform: 'android',
        ),
      ]);

      final navigated = <NotificationMessage>[];
      controller.setNavigationHandler(navigated.add);
      expect(navigated, [msg]);
    },
  );
}
