import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:fiuuassistant/services/auth_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/firebase_notification_analytics_data_source.dart';
import '../../data/datasources/firebase_notification_metrics_remote_data_source.dart';
import '../../data/datasources/firebase_notification_messaging_data_source.dart';
import '../../data/datasources/firebase_notification_open_remote_data_source.dart';
import '../../data/datasources/flutter_local_notification_data_source.dart';
import '../../data/datasources/firestore_notification_remote_data_source.dart';
import '../../data/datasources/notification_device_identity_data_source.dart';
import '../../data/datasources/notification_local_data_source.dart';
import '../../data/datasources/notification_analytics_data_source.dart';
import '../../data/datasources/notification_metrics_remote_data_source.dart';
import '../../data/datasources/notification_messaging_data_source.dart';
import '../../data/datasources/notification_open_remote_data_source.dart';
import '../../data/datasources/notification_remote_data_source.dart';
import '../../data/repository/notification_metrics_repository_impl.dart';
import '../../data/repository/notification_metrics_query_repository_impl.dart';
import '../../data/repository/notification_repository_impl.dart';
import '../../domain/entities/notification_preferences.dart';
import '../../domain/entities/notification_metrics.dart';
import '../../domain/enums/notification_permission_status.dart';
import '../../domain/repository/notification_metrics_repository.dart';
import '../../domain/repository/notification_metrics_query_repository.dart';
import '../../domain/repository/notification_repository.dart';
import '../../domain/usecases/get_notification_metrics.dart';
import '../../domain/usecases/get_notification_permission_status.dart';
import '../../domain/usecases/get_notification_preferences.dart';
import '../../domain/usecases/record_notification_delivery.dart';
import '../../domain/usecases/record_notification_delivery_failure.dart';
import '../../domain/usecases/record_notification_open.dart';
import '../../domain/usecases/register_notification_device.dart';
import '../../domain/usecases/request_notification_permission.dart';
import '../../domain/usecases/sync_notification_device_for_session.dart';
import '../../domain/usecases/unregister_notification_device.dart';
import '../../domain/usecases/update_notification_preferences.dart';
import '../controllers/notification_reception_controller.dart';
import '../controllers/notification_session_sync_controller.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError(
    'sharedPreferencesProvider debe sobrescribirse en ProviderScope.',
  ),
);

final notificationFirebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final notificationFirebaseFirestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

final notificationFirebaseMessagingProvider = Provider<FirebaseMessaging>(
  (ref) => FirebaseMessaging.instance,
);

final notificationMessagingDataSourceProvider =
    Provider<NotificationMessagingDataSource>((ref) {
      return FirebaseNotificationMessagingDataSource(
        messaging: ref.watch(notificationFirebaseMessagingProvider),
      );
    });

final notificationLocalDataSourceProvider =
    Provider<NotificationLocalDataSource>((ref) {
      return FlutterLocalNotificationDataSource();
    });

final notificationReceptionControllerProvider =
    Provider<NotificationReceptionController>((ref) {
      final controller = NotificationReceptionController(
        messagingDataSource: ref.watch(notificationMessagingDataSourceProvider),
        localDataSource: ref.watch(notificationLocalDataSourceProvider),
        recordNotificationOpen: ref.watch(recordNotificationOpenProvider),
        recordNotificationDelivery: ref.watch(recordNotificationDeliveryProvider),
        recordNotificationDeliveryFailure: ref.watch(
          recordNotificationDeliveryFailureProvider,
        ),
      );
      ref.onDispose(() => unawaited(controller.dispose()));
      return controller;
    });

final notificationRemoteDataSourceProvider =
    Provider<NotificationRemoteDataSource>((ref) {
      return FirestoreNotificationRemoteDataSource(
        firestore: ref.watch(notificationFirebaseFirestoreProvider),
      );
    });

final notificationDeviceIdentityDataSourceProvider =
    Provider<NotificationDeviceIdentityDataSource>((ref) {
      return NotificationDeviceIdentityDataSourceImpl(
        preferences: ref.watch(sharedPreferencesProvider),
      );
    });

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  final repository = NotificationRepositoryImpl(
    firebaseAuth: ref.watch(notificationFirebaseAuthProvider),
    messagingDataSources: ref.watch(notificationMessagingDataSourceProvider),
    remoteDataSource: ref.watch(notificationRemoteDataSourceProvider),
    deviceIdentityDatasourse: ref.watch(
      notificationDeviceIdentityDataSourceProvider,
    ),
  );

  ref.onDispose(() => unawaited(repository.dispose()));
  return repository;
});

final requestNotificationPermissionProvider =
    Provider<RequestNotificationPermission>((ref) {
      return RequestNotificationPermission(
        ref.watch(notificationRepositoryProvider),
      );
    });

final getNotificationPermissionStatusProvider =
    Provider<GetNotificationPermissionStatus>((ref) {
      return GetNotificationPermissionStatus(
        ref.watch(notificationRepositoryProvider),
      );
    });

final getNotificationPreferencesProvider = Provider<GetNotificationPreferences>(
  (ref) {
    return GetNotificationPreferences(
      ref.watch(notificationRepositoryProvider),
    );
  },
);

final updateNotificationPreferencesProvider =
    Provider<UpdateNotificationPreferences>((ref) {
      return UpdateNotificationPreferences(
        ref.watch(notificationRepositoryProvider),
      );
    });

final registerNotificationDeviceProvider = Provider<RegisterNotificationDevice>(
  (ref) {
    return RegisterNotificationDevice(
      ref.watch(notificationRepositoryProvider),
    );
  },
);

final unregisterNotificationDeviceProvider =
    Provider<UnregisterNotificationDevice>((ref) {
      return UnregisterNotificationDevice(
        ref.watch(notificationRepositoryProvider),
      );
    });

final notificationPermissionStatusProvider =
    FutureProvider.autoDispose<NotificationPermissionStatus>((ref) {
      return ref.watch(getNotificationPermissionStatusProvider).call();
    });

final notificationPreferencesProvider =
    FutureProvider.autoDispose<NotificationPreferences>((ref) {
      return ref.watch(getNotificationPreferencesProvider).call();
    });
final syncNotificationDeviceForSessionProvider =
    Provider<SyncNotificationDeviceForSession>((ref) {
      return SyncNotificationDeviceForSession(
        ref.watch(notificationRepositoryProvider),
      );
    });

final notificationSessionSyncControllerProvider =
    Provider.autoDispose<NotificationSessionSyncController>((ref) {
      final controller = NotificationSessionSyncController(
        auth: ref.watch(notificationFirebaseAuthProvider),
        syncDevice: ref.watch(syncNotificationDeviceForSessionProvider),
      );

      ref.onDispose(() {
        unawaited(controller.dispose());
      });

      return controller;
    });

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    auth: ref.watch(notificationFirebaseAuthProvider),
    unregisterNotificationDevice: ref.watch(
      unregisterNotificationDeviceProvider,
    ),
    syncNotificationDeviceForSession: ref.watch(
      syncNotificationDeviceForSessionProvider,
    ),
  );
});

final notificationFirebaseAnalyticsProvider = Provider<FirebaseAnalytics>(
  (ref) => FirebaseAnalytics.instance,
);

final notificationAnalyticsDataSourceProvider =
    Provider<NotificationAnalyticsDataSource>((ref) {
      return FirebaseNotificationAnalyticsDataSource(
        analytics: ref.watch(notificationFirebaseAnalyticsProvider),
      );
    });

final notificationMetricsRepositoryProvider =
    Provider<NotificationMetricsRepository>((ref) {
      return NotificationMetricsRepositoryImpl(
        analyticsDataSource: ref.watch(notificationAnalyticsDataSourceProvider),
        remoteDataSource: ref.watch(notificationOpenRemoteDataSourceProvider),
      );
    });

/// Provider para registrar la RECEPCION de notificaciones (dispositivo recibio)
final recordNotificationDeliveryProvider = Provider<RecordNotificationDelivery>((ref) {
  return RecordNotificationDelivery(
    ref.watch(notificationMetricsRepositoryProvider),
  );
});

/// Provider para registrar FALLOS al mostrar o procesar notificaciones
final recordNotificationDeliveryFailureProvider =
    Provider<RecordNotificationDeliveryFailure>((ref) {
      return RecordNotificationDeliveryFailure(
        ref.watch(notificationMetricsRepositoryProvider),
      );
    });

/// Provider para registrar la APERTURA de notificaciones (usuario interactuo)
final recordNotificationOpenProvider = Provider<RecordNotificationOpen>((ref) {
  return RecordNotificationOpen(
    ref.watch(notificationMetricsRepositoryProvider),
  );
});

final notificationFirebaseFunctionsProvider = Provider<FirebaseFunctions>(
  (ref) => FirebaseFunctions.instanceFor(region: 'us-central1'),
);

final notificationOpenRemoteDataSourceProvider =
    Provider<NotificationOpenRemoteDataSource>((ref) {
      return FirebaseNotificationOpenRemoteDataSource(
        functions: ref.watch(notificationFirebaseFunctionsProvider),
      );
    });

final notificationMetricsRemoteDataSourceProvider =
    Provider<NotificationMetricsRemoteDataSource>((ref) {
      return FirebaseNotificationMetricsRemoteDataSource(
        functions: ref.watch(notificationFirebaseFunctionsProvider),
      );
    });

final notificationMetricsQueryRepositoryProvider =
    Provider<NotificationMetricsQueryRepository>((ref) {
      return NotificationMetricsQueryRepositoryImpl(
        remoteDataSource: ref.watch(
          notificationMetricsRemoteDataSourceProvider,
        ),
      );
    });

final getNotificationMetricsUseCaseProvider = Provider<GetNotificationMetrics>((
  ref,
) {
  return GetNotificationMetrics(
    ref.watch(notificationMetricsQueryRepositoryProvider),
  );
});

final notificationMetricsProvider = FutureProvider.autoDispose
    .family<NotificationMetrics, int>((ref, days) {
      return ref.watch(getNotificationMetricsUseCaseProvider).call(days: days);
    });
