import 'package:flutter_test/flutter_test.dart';
import 'package:fiuuassistant/features/notifications/data/datasources/notification_analytics_data_source.dart';
import 'package:fiuuassistant/features/notifications/data/datasources/notification_open_remote_data_source.dart';
import 'package:fiuuassistant/features/notifications/data/repository/notification_metrics_repository_impl.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_delivery_failure_reason.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_open_source.dart';
import 'package:fiuuassistant/features/notifications/domain/enums/notification_type.dart';

class _FakeAnalyticsDataSource implements NotificationAnalyticsDataSource {
  final List<String> loggedOpenIds = [];

  @override
  Future<void> logNotificationOpened({
    required String notificationId,
    required NotificationType type,
    required NotificationOpenSource source,
    required String platform,
  }) async {
    loggedOpenIds.add(notificationId);
  }
}

class _FakeOpenRemoteDataSource implements NotificationOpenRemoteDataSource {
  final List<({String id, String platform})> deliveries = [];
  final List<
    ({
      String id,
      String platform,
      NotificationDeliveryFailureReason reason,
      String? detail,
    })
  >
  failures = [];
  final List<({String id, NotificationOpenSource source, String platform})>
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
      detail: failureReason,
    ));
  }

  @override
  Future<void> recordOpen({
    required String notificationId,
    required NotificationOpenSource source,
    required String platform,
  }) async {
    opens.add((id: notificationId, source: source, platform: platform));
  }
}

void main() {
  late _FakeAnalyticsDataSource analyticsDataSource;
  late _FakeOpenRemoteDataSource remoteDataSource;
  late NotificationMetricsRepositoryImpl repository;

  setUp(() {
    analyticsDataSource = _FakeAnalyticsDataSource();
    remoteDataSource = _FakeOpenRemoteDataSource();
    repository = NotificationMetricsRepositoryImpl(
      analyticsDataSource: analyticsDataSource,
      remoteDataSource: remoteDataSource,
    );
  });

  test('recordDelivery delegates non-empty IDs and ignores blanks', () async {
    await repository.recordDelivery(notificationId: '   ', platform: 'android');
    expect(remoteDataSource.deliveries, isEmpty);

    await repository.recordDelivery(
      notificationId: 'abc123',
      platform: 'android',
    );
    expect(remoteDataSource.deliveries, [(id: 'abc123', platform: 'android')]);
  });

  test(
    'recordDeliveryFailure forwards reason and detail for non-empty IDs',
    () async {
      await repository.recordDeliveryFailure(
        notificationId: '',
        platform: 'ios',
        reason: NotificationDeliveryFailureReason.localDisplayFailed,
      );
      expect(remoteDataSource.failures, isEmpty);

      await repository.recordDeliveryFailure(
        notificationId: 'job-1',
        platform: 'android',
        reason: NotificationDeliveryFailureReason.localDisplayFailed,
        failureReason: 'PlatformException',
      );
      expect(remoteDataSource.failures, [
        (
          id: 'job-1',
          platform: 'android',
          reason: NotificationDeliveryFailureReason.localDisplayFailed,
          detail: 'PlatformException',
        ),
      ]);
    },
  );

  test('recordOpen sends both analytics and remote open events', () async {
    await repository.recordOpen(
      notificationId: 'job-2',
      type: NotificationType.moodReminder,
      source: NotificationOpenSource.remoteBackground,
      platform: 'android',
    );

    expect(analyticsDataSource.loggedOpenIds, ['job-2']);
    expect(remoteDataSource.opens, [
      (
        id: 'job-2',
        source: NotificationOpenSource.remoteBackground,
        platform: 'android',
      ),
    ]);
  });
}
