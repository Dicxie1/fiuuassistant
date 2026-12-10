import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:fiuuassistant/features/auth/presentation/widgets/email_login_bottom_sheet.dart';
import 'package:fiuuassistant/features/auth/presentation/widgets/login_buttons_widget.dart';
import 'package:fiuuassistant/features/notifications/presentation/providers/notification_providers.dart';
import 'package:fiuuassistant/services/auth_service.dart';

class MoodAuthGuardScreen extends ConsumerStatefulWidget {
  const MoodAuthGuardScreen({super.key});

  @override
  ConsumerState<MoodAuthGuardScreen> createState() => _MoodAuthGuardScreen();
}

class _MoodAuthGuardScreen extends ConsumerState<MoodAuthGuardScreen> {
  bool _isLoading = false;
  late final AuthService _authService;

  @override
  void initState() {
    super.initState();
    _authService = ref.read(authServiceProvider);
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      await _authService.signInWithGoogle();
    } on GoogleSignInException catch (e) {
      _showSnackBar('Conexión cancelada o rechazada.', Colors.orangeAccent);
      debugPrint(
        "Error de Google Sign In: código ${e.code.name} - ${e.description}",
      );
    } catch (e) {
      _showSnackBar('Error al conectar con Google.', Colors.redAccent);
      debugPrint("Error inesperado de inicio de sesión: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithApple() async {
    setState(() => _isLoading = true);
    try {
      // TODO: Implementar con sign_in_with_apple package
      _showSnackBar('Conectando con Apple ID...', const Color(0xFF58A6A6));
    } catch (e) {
      _showSnackBar('Error al conectar con Apple.', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openEmailLoginSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EmailLoginBottomSheet(
        authService: _authService,
        onLoadingChanged: (isLoading) => setState(() => _isLoading = isLoading),
      ),
    );
  }

  void _showSnackBar(String message, Color bgColor) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: bgColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F7),
      body: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.lock_person_outlined,
              size: 80,
              color: Color(0xFF4A6A6A),
            ),
            const SizedBox(height: 12),
            const Text(
              "Tu Diario emocional",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey, height: 1.5),
            ),
            const SizedBox(height: 32),
            const Text(
              'Para registrar tu estado de ánimo diario y cuidar tu bienestar, necesitas iniciar sesión en la plataforma.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey, height: 1.5),
            ),
            const SizedBox(height: 40),

            // ✅ Widget reutilizable
            LoginButtonsWidget(
              isLoading: _isLoading,
              onEmailLoginPressed: _openEmailLoginSheet,
              onGoogleLoginPressed: _signInWithGoogle,
              onAppleLoginPressed: _signInWithApple,
            ),
          ],
        ),
      ),
    );
  }
}
