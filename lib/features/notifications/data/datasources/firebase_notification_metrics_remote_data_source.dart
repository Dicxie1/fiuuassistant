import 'package:cloud_functions/cloud_functions.dart';

import 'notification_metrics_remote_data_source.dart';

class FirebaseNotificationMetricsRemoteDataSource
    implements NotificationMetricsRemoteDataSource {
  FirebaseNotificationMetricsRemoteDataSource({
    required FirebaseFunctions functions,
  }) : _functions = functions;

  final FirebaseFunctions _functions;

  @override
  Future<Map<String, dynamic>> getMetrics({required int days}) async {
    final result = await _functions
        .httpsCallable('getNotificationMetrics')
        .call({'days': days});
    final data = result.data;

    if (data is! Map) {
      throw const FormatException(
        'La respuesta de métricas de notificaciones no es válida.',
      );
    }

    return Map<String, dynamic>.from(data);
  }
}
