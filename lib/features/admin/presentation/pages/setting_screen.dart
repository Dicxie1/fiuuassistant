import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

// ==================== MODELOS ====================
enum ThemeMode { system, light, dark }

// Extensión para ThemeMode con métodos displayName e icon
extension ThemeModeExtension on ThemeMode {
  String get displayName {
    switch (this) {
      case ThemeMode.system:
        return 'Sistema';
      case ThemeMode.light:
        return 'Claro';
      case ThemeMode.dark:
        return 'Oscuro';
    }
  }

  IconData get icon {
    switch (this) {
      case ThemeMode.system:
        return Icons.brightness_auto;
      case ThemeMode.light:
        return Icons.brightness_7;
      case ThemeMode.dark:
        return Icons.brightness_2;
    }
  }
}

// Modelo de usuario para ajustes
class SettingsUser {
  final String name;
  final String email;
  final String? photoUrl;
  final ThemeMode theme;
  final String language;
  final bool notificationsEnabled;
  final bool emailNotifications;
  final bool pushNotifications;
  final bool morningReminders;
  final bool eveningReminders;

  const SettingsUser({
    required this.name,
    required this.email,
    this.photoUrl,
    this.theme = ThemeMode.system,
    this.language = 'Español',
    this.notificationsEnabled = true,
    this.emailNotifications = true,
    this.pushNotifications = true,
    this.morningReminders = true,
    this.eveningReminders = false,
  });
}

// ==================== WIDGET PRINCIPAL ====================
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final userfirebase = FirebaseAuth.instance.currentUser;
  @override
  Widget build(BuildContext context) {
    // Datos ficticios del usuario
    const user = SettingsUser(
      name: 'María López',
      email: 'maria.lopez@ejemplo.com',
    );

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ===== PERFIL =====
            _Section(
              title: '👤 Perfil',
              children: [
                _SettingsTile(
                  leading: const Icon(Icons.person_outline, color: Colors.blue),
                  title: 'Foto de perfil',
                  trailing: _UserAvatar(
                    name: user.name,
                    photoUrl: userfirebase?.phoneNumber,
                  ),
                ),
                _SettingsTile(
                  leading: const Icon(Icons.person, color: Colors.blue),
                  title: 'Nombre',
                  subtitle: user.name,
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
                _SettingsTile(
                  leading: const Icon(Icons.email, color: Colors.blue),
                  title: 'Correo electrónico',
                  subtitle: user.email,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ===== APARIENCIA =====
            _Section(
              title: '🎨 Apariencia',
              children: [
                _SettingsTile(
                  leading: const Icon(Icons.palette, color: Colors.purple),
                  title: 'Tema',
                  trailing: _ThemeSelector(theme: user.theme),
                ),
                _SettingsTile(
                  leading: const Icon(Icons.language, color: Colors.purple),
                  title: 'Idioma',
                  subtitle: user.language,
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ===== NOTIFICACIONES =====
            _Section(
              title: '🔔 Notificaciones',
              children: [
                _SwitchTile(
                  leading: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.orange,
                  ),
                  title: 'Notificaciones generales',
                  value: user.notificationsEnabled,
                ),
                _SwitchTile(
                  leading: const Icon(Icons.mail_outline, color: Colors.orange),
                  title: 'Notificaciones por email',
                  value: user.emailNotifications,
                ),
                _SwitchTile(
                  leading: const Icon(
                    Icons.push_pin_outlined,
                    color: Colors.orange,
                  ),
                  title: 'Notificaciones push',
                  value: user.pushNotifications,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ===== RECORDATORIOS =====
            _Section(
              title: '⏰ Recordatorios',
              children: [
                _SwitchTile(
                  leading: const Icon(Icons.alarm, color: Colors.green),
                  title: 'Recordatorio matutino',
                  subtitle: '8:00 AM - Inicio de día',
                  value: user.morningReminders,
                ),
                _SwitchTile(
                  leading: const Icon(
                    Icons.nightlight_round,
                    color: Colors.green,
                  ),
                  title: 'Recordatorio vespertino',
                  subtitle: '8:00 PM - Reflexión',
                  value: user.eveningReminders,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ===== SUSCRIPCIÓN =====
            _Section(
              title: '💳 Suscripción',
              children: [
                _SettingsTile(
                  leading: const Icon(Icons.star, color: Colors.amber),
                  title: 'Plan actual',
                  subtitle: 'Premium',
                  trailing: const _StatusBadge(
                    text: 'Activo',
                    color: Colors.green,
                  ),
                ),
                _SettingsTile(
                  leading: const Icon(Icons.credit_card, color: Colors.amber),
                  title: 'Gestionar suscripción',
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
                _SettingsTile(
                  leading: const Icon(Icons.history, color: Colors.amber),
                  title: 'Historial de pagos',
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ===== PRIVACIDAD =====
            _Section(
              title: '🔒 Privacidad',
              children: [
                _SettingsTile(
                  leading: const Icon(Icons.lock_outline, color: Colors.red),
                  title: 'Cambiar contraseña',
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
                _SettingsTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: 'Eliminar cuenta',
                  subtitle: 'Borra permanentemente tu cuenta',
                  textColor: Colors.red,
                  trailing: const Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ===== SOBRE LA APP =====
            _Section(
              title: 'ℹ️ Sobre FiuuAssistant',
              children: [
                _SettingsTile(
                  leading: const Icon(Icons.info_outline, color: Colors.grey),
                  title: 'Versión',
                  subtitle: '2.1.0 (Build 45)',
                ),
                _SettingsTile(
                  leading: const Icon(
                    Icons.description_outlined,
                    color: Colors.grey,
                  ),
                  title: 'Términos de servicio',
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
                _SettingsTile(
                  leading: const Icon(
                    Icons.policy_outlined,
                    color: Colors.grey,
                  ),
                  title: 'Política de privacidad',
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
                _SettingsTile(
                  leading: const Icon(Icons.mail_outline, color: Colors.grey),
                  title: 'Contáctanos',
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ===== BOTÓN DE LOGOUT =====
            Center(child: _LogoutButton()),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

// ==================== WIDGETS DE APOYO ====================

// Sección con título
class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }
}

// Tile genérico para ajustes
class _SettingsTile extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? textColor;
  final VoidCallback? onTap;

  const _SettingsTile({
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.textColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              if (leading != null) leading!,
              if (leading != null) const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: textColor ?? Colors.black87,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

// Tile con switch
class _SwitchTile extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final bool value;

  const _SwitchTile({
    this.leading,
    required this.title,
    this.subtitle,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return _SettingsTile(
      leading: leading,
      title: title,
      subtitle: subtitle,
      trailing: Switch(
        value: value,
        onChanged: (newValue) {}, // Prototipo: no hace nada
        activeColor: Colors.blue.shade800,
      ),
    );
  }
}

// Avatar de usuario
class _UserAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;

  const _UserAvatar({required this.name, this.photoUrl});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 24,
      backgroundColor: Colors.blue.shade100,
      child: photoUrl != null
          ? ClipOval(child: Image.network(photoUrl!))
          : Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Colors.blue,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
    );
  }
}

// Selector de tema (solo visual)
class _ThemeSelector extends StatelessWidget {
  final ThemeMode theme;

  const _ThemeSelector({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(theme.icon, size: 18, color: Colors.grey.shade700),
          const SizedBox(width: 8),
          Text(theme.displayName),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_drop_down, size: 18, color: Colors.grey),
        ],
      ),
    );
  }
}

// Badge de estado
class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _StatusBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// Botón de logout
class _LogoutButton extends StatelessWidget {
  const _LogoutButton();

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () {},
      icon: const Icon(Icons.logout, color: Colors.red),
      label: const Text('Cerrar sesión'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.red.shade50,
        foregroundColor: Colors.red.shade800,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
    );
  }
}
