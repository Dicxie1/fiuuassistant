import '../../domain/entities/notification_metric_day.dart';
import '../../domain/entities/notification_metrics.dart';

class NotificationMetricsModel extends NotificationMetrics {
  const NotificationMetricsModel({
    required super.days,
    required super.fromLocalDate,
    required super.toLocalDate,
    required super.totalSent,
    required super.totalOpened,
    required super.totalFailed,
    required super.totalRetryable,
    required super.byType,
    required super.failedByReason,
    required super.retryableByReason,
    required super.daily,
  });

  factory NotificationMetricsModel.fromMap(Map<String, dynamic> map) {
    final daily = <NotificationMetricDay>[];
    final rawDaily = map['daily'];
    if (rawDaily is List) {
      for (final value in rawDaily) {
        if (value is! Map) continue;
        final day = Map<String, dynamic>.from(value);
        daily.add(
          NotificationMetricDay(
            localDate: day['localDate'] is String
                ? day['localDate'] as String
                : '',
            sentCount: _readInt(day['sentCount']),
            openCount: _readInt(day['openCount']),
            failedCount: _readInt(day['failedCount']),
            retryableCount: _readInt(day['retryableCount']),
          ),
        );
      }
    }

    return NotificationMetricsModel(
      days: _readInt(map['days']),
      fromLocalDate: map['fromLocalDate'] is String
          ? map['fromLocalDate'] as String
          : '',
      toLocalDate: map['toLocalDate'] is String
          ? map['toLocalDate'] as String
          : '',
      totalSent: _readInt(map['totalSent']),
      totalOpened: _readInt(map['totalOpened']),
      totalFailed: _readInt(map['totalFailed']),
      totalRetryable: _readInt(map['totalRetryable']),
      byType: Map.unmodifiable(_readIntMap(map['byType'])),
      failedByReason: Map.unmodifiable(_readIntMap(map['failedByReason'])),
      retryableByReason: Map.unmodifiable(
        _readIntMap(map['retryableByReason']),
      ),
      daily: List.unmodifiable(daily),
    );
  }

  static Map<String, int> _readIntMap(Object? value) {
    final result = <String, int>{};
    if (value is Map) {
      for (final entry in value.entries) {
        if (entry.key is String) {
          result[entry.key as String] = _readInt(entry.value);
        }
      }
    }
    return result;
  }

  static int _readInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
