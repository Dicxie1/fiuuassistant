import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fiuuassistant/features/notifications/data/datasources/notification_remote_data_source.dart';
import '../datasources/notification_device_identity_data_source.dart';
import '../../domain/entities/notification_preferences.dart';
import '../../domain/enums/notification_device_sync_result.dart';
import '../../domain/enums/notification_permission_status.dart';
import '../../domain/repository/notification_repository.dart';
import '../datasources/notification_messaging_data_source.dart';
import '../models/notification_device_model.dart';
import '../models/notification_preferences_model.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final FirebaseAuth _firebaseAuth;
  final NotificationMessagingDataSource _messagingDataSource;
  final NotificationRemoteDataSource _remoteDataSource;

  StreamSubscription<String>? _tokenRefreshSubscription;

  final NotificationDeviceIdentityDataSource _deviceIdentityDataSource;

  NotificationRepositoryImpl({
    required FirebaseAuth firebaseAuth,
    required NotificationMessagingDataSource messagingDataSources,
    required NotificationRemoteDataSource remoteDataSource,
    required NotificationDeviceIdentityDataSource deviceIdentityDatasourse,
  }) : _firebaseAuth = firebaseAuth,
       _messagingDataSource = messagingDataSources,
       _remoteDataSource = remoteDataSource,
       _deviceIdentityDataSource = deviceIdentityDatasourse;

  Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
  }

  /// Permisions
  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    return _messagingDataSource.requestPermission();
  }

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() {
    return _messagingDataSource.getPermissionStatus();
  }

  // devices registration
  @override
  Future<void> registerCurrentDevice() async {
    final user = _requireCurrentUser();
    final permissionStatus = await _messagingDataSource.getPermissionStatus();
    if (!permissionStatus.canShowNotifications) {
      throw StateError('No se ha concedido los permisos de notificación');
    }
    final token = await _messagingDataSource.getToken();
    if (token == null || token.isEmpty) {
      throw StateError('No fue posible obtener el token de Firebase Messagin');
    }
    final deviceId = await _deviceIdentityDataSource.getOrCreateDeviceId();
    final device = _buildDevice(deviceId: deviceId, token: token);
    await _remoteDataSource.saveDevice(userId: user.uid, device: device);
    await _listenTokenRefresh(userId: user.uid, deviceId: deviceId);
  }

  User _requireCurrentUser() {
    final user = _firebaseAuth.currentUser;
    if (user == null) throw StateError('No existe usuario autenticado');
    return user;
  }

  NotificationDeviceModel _buildDevice({
    required String deviceId,
    required String token,
  }) {
    return NotificationDeviceModel(
      deviceId: deviceId,
      fcmToken: token,
      platform: _messagingDataSource.platform,
      enabled: true,
      lastSeenAt: DateTime.now().toUtc(),
    );
  }

  Future<void> _listenTokenRefresh({
    required String userId,
    required String deviceId,
  }) async {
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = _messagingDataSource.onTokenRefresh.listen(
      (newToken) {
        unawaited(
          _updateRefreshedToken(
            userId: userId,
            deviceId: deviceId,
            newToken: newToken,
          ),
        );
      },
      onError: (Object error, StackTrace stackTrace) {
        // El registro inicial ya existe. Un error de este stream
        // no debe interrumpir el funcionamiento de la aplicación.
        // El próximo inicio de sesión puede volver a registrar el token.
      },
    );
  }

  /// Device unregistration
  @override
  Future<void> unregisterCurrentDevice() async {
    final user = _firebaseAuth.currentUser;

    // Evitar que el listener continúe escribiendo después del logout.
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;

    if (user == null) return;

    final deviceId = await _deviceIdentityDataSource.getDeviceId();

    if (deviceId == null || deviceId.isEmpty) return;

    await _remoteDataSource.disableDevice(userId: user.uid, deviceId: deviceId);
  }

  /// Notification preferencies

  @override
  Future<NotificationPreferences> getPreferences() async {
    final user = _requireCurrentUser();

    final preferences = await _remoteDataSource.getPreferences(
      userId: user.uid,
    );

    return preferences ?? const NotificationPreferencesModel();
  }

  @override
  Future<void> updatePreferences(NotificationPreferences preferences) async {
    final user = _requireCurrentUser();

    final model = NotificationPreferencesModel.fromEntity(preferences);

    await _remoteDataSource.savePreferences(
      userId: user.uid,
      preferences: model,
    );
  }

  Future<void> _updateRefreshedToken({
    required String userId,
    required String deviceId,
    required String newToken,
  }) async {
    try {
      final currentUser = _firebaseAuth.currentUser;

      // Evitar registrar un token en una cuenta diferente.
      if (currentUser == null || currentUser.uid != userId) {
        return;
      }

      if (newToken.isEmpty) return;

      final device = _buildDevice(deviceId: deviceId, token: newToken);

      await _remoteDataSource.saveDevice(userId: userId, device: device);
    } catch (error) {
      // Registrar el error sin exponer el token FCM en los logs.
      // El backend debe considerar la fecha de última actualización.
    }
  }

  @override
  Future<NotificationDeviceSyncResult> syncCurrentDeviceWithServer({
    String? expectedUserId,
  }) async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      return NotificationDeviceSyncResult.sessionChanged;
    }

    if (expectedUserId != null && expectedUserId != user.uid) {
      return NotificationDeviceSyncResult.sessionChanged;
    }

    final preferences = await _remoteDataSource.getPreferences(
      userId: user.uid,
    );

    if (_firebaseAuth.currentUser?.uid != user.uid) {
      return NotificationDeviceSyncResult.sessionChanged;
    }

    if (preferences?.enabled != true) {
      await _disableDeviceForUser(userId: user.uid);
      return NotificationDeviceSyncResult.disabledByPreferences;
    }

    final permissionStatus = await _messagingDataSource.getPermissionStatus();
    if (!permissionStatus.canShowNotifications) {
      await _disableDeviceForUser(userId: user.uid);
      return NotificationDeviceSyncResult.permissionRequired;
    }
    final token = await _messagingDataSource.getToken();
    if (token == null || token.isEmpty) {
      throw StateError('No fue posible obtener el token de Firebase Messagin');
    }

    final deviceId = await _deviceIdentityDataSource.getOrCreateDeviceId();
    if (_firebaseAuth.currentUser?.uid != user.uid) {
      return NotificationDeviceSyncResult.sessionChanged;
    }
    final device = _buildDevice(deviceId: deviceId, token: token);

    await _remoteDataSource.saveDevice(userId: user.uid, device: device);

    if (_firebaseAuth.currentUser?.uid != user.uid) {
      return NotificationDeviceSyncResult.sessionChanged;
    }
    await _listenTokenRefresh(userId: user.uid, deviceId: deviceId);

    return NotificationDeviceSyncResult.registered;
  }

  Future<void> _disableDeviceForUser({required String userId}) async {
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    if (_firebaseAuth.currentUser?.uid != userId) return;
    final deviceId = await _deviceIdentityDataSource.getDeviceId();
    if (deviceId == null || deviceId.isEmpty) return;
    if (_firebaseAuth.currentUser?.uid != userId) return;

    await _remoteDataSource.disableDevice(userId: userId, deviceId: deviceId);
  }
}
