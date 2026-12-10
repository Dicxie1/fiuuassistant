import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:fiuuassistant/features/notifications/domain/usecases/unregister_notification_device.dart';
import './sync_service.dart';

class AuthService {
  AuthService({
    FirebaseAuth? auth,
    required UnregisterNotificationDevice unregisterNotificationDevice,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _unregisterNotificationDevice = unregisterNotificationDevice;

  final FirebaseAuth _auth;
  final UnregisterNotificationDevice _unregisterNotificationDevice;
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
      }
      return userCredential.user;
    } catch (e) {
      print('Error signing in with Google: $e');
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
