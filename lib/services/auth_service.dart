import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:fiuuassistant/features/notifications/domain/usecases/unregister_notification_device.dart';
import 'package:fiuuassistant/features/notifications/domain/usecases/sync_notification_device_for_session.dart';
import './sync_service.dart';

class AuthService {
  AuthService({
    FirebaseAuth? auth,
    required UnregisterNotificationDevice unregisterNotificationDevice,
    SyncNotificationDeviceForSession? syncNotificationDeviceForSession,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _unregisterNotificationDevice = unregisterNotificationDevice,
       _syncNotificationDeviceForSession = syncNotificationDeviceForSession;

  final FirebaseAuth _auth;
  final UnregisterNotificationDevice _unregisterNotificationDevice;
  final SyncNotificationDeviceForSession? _syncNotificationDeviceForSession;
  final SyncService _syncService = SyncService();

  Future<User?> getCurrentUser() async {
    return _auth.currentUser;
  }

  Future<User?> signInWithGoogle() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn.instance;
      await googleSignIn.initialize();
      final GoogleSignInAccount googleUser = await googleSignIn.authenticate();
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );
      final user = userCredential.user;
      if (user != null) {
        // Set up real-time listener after successful sign-in
        _syncService.setupRealTimeListener();
        
        // ✅ REGISTRO DE DISPOSITIVO AUTOMÁTICO AL INICIAR SESIÓN
        if (_syncNotificationDeviceForSession != null) {
          await _syncNotificationDeviceForSession.call();
        }
      }
      return userCredential.user;
    } catch (e) {
      print('Error signing in with Google: $e');
      rethrow;
    }
  }

  Future<User?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = userCredential.user;
      if (user != null) {
        // Set up real-time listener after successful sign-in
        _syncService.setupRealTimeListener();
        
        // ✅ REGISTRO DE DISPOSITIVO AUTOMÁTICO AL INICIAR SESIÓN
        if (_syncNotificationDeviceForSession != null) {
          await _syncNotificationDeviceForSession.call();
        }
      }
      return user;
    } catch (e) {
      print('Error signing in with email and password: $e');
      rethrow;
    }
  }

  Future<void> signOut({bool forceOnDeviceUnregisterFailure = false}) async {
    try {
      await _unregisterNotificationDevice.call();
    } catch (error, stackTrace) {
      // No se deben incluir tokens FCM en el log.
      debugPrint('No se pudo desactivar el dispositivo FCM: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!forceOnDeviceUnregisterFailure) rethrow;
    }

    await _auth.signOut();
  }
}
