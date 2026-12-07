import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/firebase_notification_messaging_data_source.dart';
import '../../data/datasources/flutter_local_notification_data_source.dart';
import '../../data/datasources/firestore_notification_remote_data_source.dart';
import '../../data/datasources/notification_device_identity_data_source.dart';
import '../../data/datasources/notification_local_data_source.dart';
import '../../data/datasources/notification_messaging_data_source.dart';
import '../../data/datasources/notification_remote_data_source.dart';
import '../../data/repository/notification_repository_impl.dart';
import '../../domain/entities/notification_preferences.dart';
import '../../domain/enums/notification_permission_status.dart';
import '../../domain/repository/notification_repository.dart';
import '../../domain/usecases/get_notification_permission_status.dart';
import '../../domain/usecases/get_notification_preferences.dart';
import '../../domain/usecases/register_notification_device.dart';
import '../../domain/usecases/request_notification_permission.dart';
import '../../domain/usecases/unregister_notification_device.dart';
import '../../domain/usecases/update_notification_preferences.dart';
import '../controllers/notification_reception_controller.dart';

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
