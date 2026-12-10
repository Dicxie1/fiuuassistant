import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../domain/enums/notification_device_sync_result.dart';
import '../../domain/usecases/sync_notification_device_for_session.dart';

class NotificationSessionSyncController {
  final FirebaseAuth _auth;
  final SyncNotificationDeviceForSession _syncDevice;
  NotificationSessionSyncController({
    required FirebaseAuth auth,
    required SyncNotificationDeviceForSession syncDevice,
  }) : _auth = auth,
       _syncDevice = syncDevice;
  StreamSubscription<User?>? _authSubscription;
  Future<void> _pendingEvents = Future<void>.value();
  String? _lastSyncedUid;

  void start() {
    if (_authSubscription != null) return;

    _authSubscription = _auth.authStateChanges().listen(
      _enqueueSync,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Error escuchando la sesión para FCM: $error');
      },
    );
  }

  void _enqueueSync(User? user) {
    _pendingEvents = _pendingEvents.then((_) async {
      try {
        await _syncFor(user);
      } catch (error, stackTrace) {
        // No imprimir el token FCM ni datos privados del usuario.
        debugPrint('No se pudo sincronizar el dispositivo FCM: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
  }

  Future<void> _syncFor(User? user) async {
    if (user == null) {
      _lastSyncedUid = null;
      return;
    }

    if (_lastSyncedUid == user.uid) return;

    final result = await _syncDevice.call(expectedUserId: user.uid);

    if (_auth.currentUser?.uid == user.uid &&
        result != NotificationDeviceSyncResult.sessionChanged) {
      _lastSyncedUid = user.uid;
    }

    if (result == NotificationDeviceSyncResult.permissionRequired) {
      debugPrint(
        'Las notificaciones están habilitadas en preferencias, '
        'pero falta el permiso del sistema.',
      );
    }
  }

  /// Permite reintentar, por ejemplo, después de guardar preferencias.
  Future<void> retryCurrentSession() async {
    final user = _auth.currentUser;
    if (user == null) return;

    _lastSyncedUid = null;
    _enqueueSync(user);
    await _pendingEvents;
  }

  Future<void> dispose() async {
    await _authSubscription?.cancel();
    _authSubscription = null;
  }
}
