import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_rol.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_status.dart';

/// Widget reutilizable para el BottomSheet de registro de nuevo usuario.
/// Este widget NO modifica archivos existentes y considera el UserModel.
///
/// Campos del UserModel considerados:
/// - uid: Se genera automáticamente con Firebase Auth
/// - displayName: Nombre del usuario (obligatorio)
/// - email: Correo electrónico (obligatorio)
/// - password: Contraseña (obligatorio, mínimo 6 caracteres)
/// - photoUrl: Opcional, se puede añadir después
/// - role: Rol del usuario (por defecto: UserRole.user)
/// - status: Estado del usuario (por defecto: UserStatus.active)
/// - createdAt: Fecha de creación (se genera automáticamente)
/// - updatedAt: Fecha de actualización (se genera automáticamente)
///
/// Uso:
/// ```dart
/// showModalBottomSheet(
///   context: context,
///   isScrollControlled: true,
///   backgroundColor: Colors.transparent,
///   builder: (context) => UserRegistrationBottomSheet(
///     onRegistrationComplete: () {
///       // Navegar o mostrar mensaje de éxito
///     },
///     onError: (error) {
///       // Manejar error
///     },
///   ),
/// );
/// ```
class UserRegistrationBottomSheet extends StatefulWidget {
  final VoidCallback? onRegistrationComplete;
  final Function(String)? onError;

  const UserRegistrationBottomSheet({
    super.key,
    this.onRegistrationComplete,
    this.onError,
  });

  @override
  State<UserRegistrationBottomSheet> createState() =>
      _UserRegistrationBottomSheetState();
}

class _UserRegistrationBottomSheetState
    extends State<UserRegistrationBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _displayNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _isRegistering = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      _showError('Las contraseñas no coinciden');
      return;
    }

    setState(() => _isRegistering = true);
    try {
      // 1. Crear usuario en Firebase Auth
      final userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );

      final user = userCredential.user;
      if (user == null) {
        throw Exception('No se pudo crear el usuario en Firebase Auth');
      }

      // 2. Actualizar displayName en Firebase Auth (opcional)
      await user.updateDisplayName(_displayNameController.text.trim());

      // 3. Guardar datos adicionales en Firestore (usando UserModel)
      final userData = {
        'displayName': _displayNameController.text.trim(),
        'email': _emailController.text.trim(),
        'photoUrl': null, // Se puede añadir después
        'role': UserRole.user.firestoreValue, // Rol por defecto: usuario
        'status': UserStatus.active.firestoreValue, // Estado por defecto: activo
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Guardar en la colección de usuarios
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set(userData);

      // 4. Notificar éxito
      if (mounted) {
        Navigator.pop(context);
        widget.onRegistrationComplete?.call();
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Error al registrar el usuario';
      if (e.code == 'email-already-in-use') {
        message = 'Este correo ya está en uso';
      } else if (e.code == 'weak-password') {
        message = 'La contraseña es demasiado débil (mínimo 6 caracteres)';
      } else if (e.code == 'invalid-email') {
        message = 'Correo electrónico no válido';
      }
      _showError(message);
    } catch (e) {
      _showError('Error inesperado: $e');
    } finally {
      if (mounted) {
        setState(() => _isRegistering = false);
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    }
    widget.onError?.call(message);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: true,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF5F7F7),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(30.0, 30.0, 30.0, 90.0),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Barra indicadora de arrastre superior
                  Center(
                    child: Container(
                      width: 45,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'Crea tu cuenta',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF4A6A6A),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 15),

                  // Input: Nombre
                  TextFormField(
                    controller: _displayNameController,
                    decoration: InputDecoration(
                      labelText: 'Nombre completo',
                      prefixIcon: const Icon(
                        Icons.person_outline,
                        color: Color(0xFF4A6A6A),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                            ? 'El nombre es obligatorio'
                            : null,
                  ),
                  const SizedBox(height: 8),

                  // Input: Email
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Correo Electrónico',
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                        color: Color(0xFF4A6A6A),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (value) =>
                        (value == null || !value.contains('@'))
                            ? 'Correo inválido'
                            : null,
                  ),
                  const SizedBox(height: 8),

                  // Input: Contraseña
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(
                        Icons.lock_outline_rounded,
                        color: Color(0xFF4A6A6A),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: const Color(0xFF4A6A6A),
                        ),
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (value) =>
                        (value == null || value.length < 6)
                            ? 'Mínimo 6 caracteres'
                            : null,
                  ),
                  const SizedBox(height: 8),

                  // Input: Confirmar Contraseña
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      labelText: 'Confirmar Contraseña',
                      prefixIcon: const Icon(
                        Icons.lock_outline_rounded,
                        color: Color(0xFF4A6A6A),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: const Color(0xFF4A6A6A),
                        ),
                        onPressed: () => setState(
                          () => _obscureConfirmPassword = !_obscureConfirmPassword,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (value) =>
                        (value == null || value.isEmpty)
                            ? 'Confirma tu contraseña'
                            : null,
                  ),
                  const SizedBox(height: 24),

                  // Botón de Registro
                  _isRegistering
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF58A6A6),
                          ),
                        )
                      : ElevatedButton(
                          onPressed: _register,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4A6A6A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Registrarme',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                  const SizedBox(height: 16),
                  // Texto para iniciar sesión
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        '¿Ya tienes cuenta?',
                        style: TextStyle(color: Colors.grey),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Iniciar sesión',
                          style: TextStyle(
                            color: Color(0xFF58A6A6),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
