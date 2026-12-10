import 'package:flutter_test/flutter_test.dart';
import 'package:fiuuassistant/features/notifications/data/models/notification_metrics_model.dart';

void main() {
  group('NotificationMetricsModel', () {
    test('fromMap parses totals, breakdowns, rates, and daily rows', () {
      final metrics = NotificationMetricsModel.fromMap({
        'days': 7,
        'fromLocalDate': '2026-12-04',
        'toLocalDate': '2026-12-10',
        'totalSent': 10,
        'totalDelivered': 8,
        'totalOpened': 4,
        'totalFailed': 2,
        'totalRetryable': 1,
        'totalTimeout': 1,
        'byType': {'mood_reminder': 6, 'mission_reminder': 4},
        'failedByReason': {'local_display_failed': 1, 'max_attempts_exceeded': 1},
        'retryableByReason': {'fcm_temporary_failure': 1},
        'timeoutByReason': {'device_no_ack': 1},
        'daily': [
          {
            'localDate': '2026-12-10',
            'sentCount': 5,
            'deliveredCount': 4,
            'openCount': 2,
            'failedCount': 1,
            'retryableCount': 0,
            'timeoutCount': 1,
          },
        ],
      });

      expect(metrics.days, 7);
      expect(metrics.fromLocalDate, '2026-12-04');
      expect(metrics.toLocalDate, '2026-12-10');
      expect(metrics.totalSent, 10);
      expect(metrics.totalDelivered, 8);
      expect(metrics.totalOpened, 4);
      expect(metrics.totalFailed, 2);
      expect(metrics.totalRetryable, 1);
      expect(metrics.totalTimeout, 1);
      expect(metrics.deliveryRate, closeTo(0.8, 0.0001));
      expect(metrics.displayRate, closeTo(0.5, 0.0001));
      expect(metrics.openRate, closeTo(0.4, 0.0001));
      expect(metrics.timeoutByReason, {'device_no_ack': 1});
      expect(metrics.failedByReason, {
        'local_display_failed': 1,
        'max_attempts_exceeded': 1,
      });
      expect(metrics.daily, hasLength(1));
      expect(metrics.daily.first.deliveredCount, 4);
      expect(metrics.daily.first.timeoutCount, 1);
    });

    test('rates return 0 when denominators are zero', () {
      final metrics = NotificationMetricsModel.fromMap({
        'days': 7,
        'totalSent': 0,
        'totalDelivered': 0,
        'totalOpened': 3,
      });

      expect(metrics.deliveryRate, 0);
      expect(metrics.displayRate, 0);
      expect(metrics.openRate, 0);
    });
  });
}
