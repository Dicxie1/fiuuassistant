import 'package:flutter/material.dart';

/// Widget reutilizable para los botones de login.
/// Centraliza la UI de autenticación en un solo lugar.
class LoginButtonsWidget extends StatelessWidget {
  final VoidCallback? onEmailLoginPressed;
  final VoidCallback? onGoogleLoginPressed;
  final VoidCallback? onAppleLoginPressed;
  final bool isLoading;
  final String emailButtonText;
  final String googleButtonText;
  final String appleButtonText;

  const LoginButtonsWidget({
    super.key,
    this.onEmailLoginPressed,
    this.onGoogleLoginPressed,
    this.onAppleLoginPressed,
    this.isLoading = false,
    this.emailButtonText = 'Iniciar Sesión',
    this.googleButtonText = 'Google',
    this.appleButtonText = 'Apple',
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Botón Email
        ElevatedButton.icon(
          onPressed: isLoading ? null : onEmailLoginPressed,
          icon: const Icon(Icons.login_rounded),
          label: Text(emailButtonText),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF58A6A6),
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            elevation: 0,
          ),
        ),

        const SizedBox(height: 24),

        // Divisor
        Row(
          children: [
            const Expanded(child: Divider(color: Colors.grey, thickness: 0.5)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                "o iniciar con",
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
            const Expanded(child: Divider(color: Colors.grey, thickness: 0.5)),
          ],
        ),

        const SizedBox(height: 24),

        // Botones Google y Apple
        if (isLoading)
          const Center(
            child: CircularProgressIndicator(color: Color(0xFF58A6A6)),
          )
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onGoogleLoginPressed,
                  icon: const Icon(
                    Icons.g_mobiledata_rounded,
                    size: 30,
                    color: Colors.blueAccent,
                  ),
                  label: Text(
                    googleButtonText,
                    style: const TextStyle(
                      color: Color(0xFF4A6A6A),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAppleLoginPressed,
                  icon: const Icon(
                    Icons.apple,
                    size: 30,
                    color: Colors.black,
                  ),
                  label: Text(
                    appleButtonText,
                    style: const TextStyle(
                      color: Color(0xFF4A6A6A),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
