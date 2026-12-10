import 'dart:developer' as developer;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

import '../../../../firebase_options.dart';
import '../../data/datasources/firebase_notification_analytics_data_source.dart';
import '../../data/datasources/firebase_notification_open_remote_data_source.dart';
import '../../data/models/notification_message_model.dart';
import '../../data/repository/notification_metrics_repository_impl.dart';
import '../../domain/usecases/record_notification_delivery.dart';

/// Handler de segundo plano para mensajes FCM en plataformas móviles.
///
/// Se ejecuta en un isolate separado cuando la app está en segundo plano o
/// terminada y confirma al backend que el dispositivo recibió la notificación.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final repository = NotificationMetricsRepositoryImpl(
      analyticsDataSource: FirebaseNotificationAnalyticsDataSource(
        analytics: FirebaseAnalytics.instance,
      ),
      remoteDataSource: FirebaseNotificationOpenRemoteDataSource(
        functions: FirebaseFunctions.instanceFor(region: 'us-central1'),
      ),
    );

    await processBackgroundNotificationDelivery(
      message: message,
      platform: currentNotificationPlatform(),
      recordDelivery: RecordNotificationDelivery(repository),
    );
  } catch (error, stackTrace) {
    developer.log(
      'Error procesando notificación en segundo plano.',
      name: 'FirebaseBackgroundMessageHandler',
      error: error,
      stackTrace: stackTrace,
    );
  }
}

/// Procesa la confirmación de entrega de un [RemoteMessage] recibido en
/// segundo plano usando el caso de uso de dominio.
Future<void> processBackgroundNotificationDelivery({
  required RemoteMessage message,
  required String platform,
  required RecordNotificationDelivery recordDelivery,
}) async {
  final notificationId = NotificationMessageModel.fromRemoteMessage(
    message,
  ).id?.trim();

  if (notificationId == null || notificationId.isEmpty) return;

  await recordDelivery.call(
    notificationId: notificationId,
    platform: platform,
  );
}

String currentNotificationPlatform() {
  if (kIsWeb) return 'web';

  return switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    TargetPlatform.macOS => 'macos',
    TargetPlatform.windows => 'windows',
    TargetPlatform.linux => 'linux',
    TargetPlatform.fuchsia => 'fuchsia',
  };
}
