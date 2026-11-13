import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_rol.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_status.dart';
import 'package:fiuuassistant/features/admin_users/domain/repositories/user_repository.dart';

class AdminUserFormDialog extends StatefulWidget {
  final UserRepository repository;

  const AdminUserFormDialog({super.key, required this.repository});

  @override
  State<AdminUserFormDialog> createState() => _AdminUserFormDialogState();
}

class _AdminUserFormDialogState extends State<AdminUserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  UserRole _role = UserRole.user;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _createUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final result = await widget.repository.addUser(
        User(
          uid: '',
          displayName: _nameController.text.trim(),
          email: _emailController.text.trim(),
          role: _role,
          status: UserStatus.active,
        ),
      );
      if (mounted) Navigator.of(context).pop(result);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _messageForFunctionsError(error);
        _isSaving = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudo crear la cuenta: $error';
        _isSaving = false;
      });
    }
  }

  String _messageForFunctionsError(FirebaseFunctionsException error) {
    return switch (error.code) {
      'unauthenticated' => 'Tu sesión expiró. Inicia sesión nuevamente.',
      'permission-denied' =>
        'Solo un administrador activo puede crear usuarios.',
      'already-exists' => 'Ya existe una cuenta con ese correo.',
      'invalid-argument' => error.message ?? 'Revisa el nombre y el correo.',
      'unavailable' => 'No se pudo conectar con el servidor. Intenta de nuevo.',
      _ => error.message ?? 'Ocurrió un error al crear la cuenta.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuevo usuario'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                enabled: !_isSaving,
                textCapitalization: TextCapitalization.words,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final name = value?.trim() ?? '';
                  if (name.isEmpty) return 'Ingresa el nombre.';
                  if (name.length > 100) return 'Máximo 100 caracteres.';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                enabled: !_isSaving,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) return 'Ingresa el correo.';
                  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                    return 'Ingresa un correo válido.';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _isSaving ? null : _createUser(),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<UserRole>(
                initialValue: _role,
                decoration: const InputDecoration(
                  labelText: 'Rol inicial',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: UserRole.user,
                    child: Text('Usuario'),
                  ),
                  DropdownMenuItem(
                    value: UserRole.editor,
                    child: Text('Editor'),
                  ),
                ],
                onChanged: _isSaving
                    ? null
                    : (value) {
                        if (value != null) setState(() => _role = value);
                      },
              ),
              const SizedBox(height: 8),
              Text(
                'Se generará un enlace para que la persona configure su contraseña. '
                'El rol de administrador se asigna por separado mediante bootstrap confiable.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _isSaving ? null : _createUser,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.person_add_alt_1),
          label: Text(_isSaving ? 'Creando...' : 'Crear usuario'),
        ),
      ],
    );
  }
}
