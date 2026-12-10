import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiuuassistant/features/notifications/presentation/widgets/notification_session_sync_bootstrap.dart';
import 'package:fiuuassistant/features/notifications/presentation/providers/notification_providers.dart';

/// Ensures authenticated accounts have a server-created Firestore profile
/// before any screen starts reading user data.
class AuthProfileBootstrapGate extends ConsumerStatefulWidget {
  final Widget child;

  const AuthProfileBootstrapGate({super.key, required this.child});

  @override
  ConsumerState<AuthProfileBootstrapGate> createState() =>
      _AuthProfileBootstrapGateState();
}

class _AuthProfileBootstrapGateState
    extends ConsumerState<AuthProfileBootstrapGate> {
  String? _bootstrappedUid;
  String? _signingOutUid;
  Future<Map<String, dynamic>>? _bootstrapFuture;

  Future<Map<String, dynamic>> _ensureProfile(User user) {
    if (_bootstrappedUid != user.uid || _bootstrapFuture == null) {
      _bootstrappedUid = user.uid;
      _bootstrapFuture = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('ensureUserProfile')
          .call()
          .then((result) => Map<String, dynamic>.from(result.data as Map))
          .catchError((error) async {
            debugPrint(
              ' Cloud Function no disponible, verificando directamente en Firestore: $error',
            );
            final doc = await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .get();
            if (doc.exists && doc.data() != null) {
              return doc.data()!;
            }
            throw error;
          });
    }
    return _bootstrapFuture!;
  }

  void _retry(User user) {
    setState(() {
      _bootstrappedUid = null;
      _bootstrapFuture = null;
    });
    _ensureProfile(user);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = authSnapshot.data;
        if (user == null) return widget.child;

        return FutureBuilder<Map<String, dynamic>>(
          future: _ensureProfile(user),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (profileSnapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('No se pudo preparar el perfil de usuario.'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => _retry(user),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            if (profileSnapshot.data?['status'] == 'disabled') {
              if (_signingOutUid != user.uid) {
                _signingOutUid = user.uid;
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!mounted) return;
                  try {
                    await ref
                        .read(authServiceProvider)
                        .signOut(forceOnDeviceUnregisterFailure: true);
                  } catch (error, stackTrace) {
                    debugPrint(
                      'No se pudo cerrar la sesión de la cuenta desactivada: '
                      '$error',
                    );
                    debugPrintStack(stackTrace: stackTrace);
                  }
                });
              }
              return const Scaffold(
                body: Center(child: Text('Esta cuenta está desactivada.')),
              );
            }

            return NotificationSessionSyncBootstrap(child: widget.child);
          },
        );
      },
    );
  }
}
