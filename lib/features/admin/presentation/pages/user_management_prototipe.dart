import 'package:flutter/material.dart';

// Enum para roles
enum UserRole {
  superAdmin,
  admin,
  therapist,
  editor,
  premium,
  basic,
}

extension UserRoleExtension on UserRole {
  String get displayName {
    switch (this) {
      case UserRole.superAdmin: return 'Super Admin';
      case UserRole.admin: return 'Admin';
      case UserRole.therapist: return 'Terapeuta';
      case UserRole.editor: return 'Editor';
      case UserRole.premium: return 'Premium';
      case UserRole.basic: return 'Básico';
    }
  }

  String get displayEmoji {
    switch (this) {
      case UserRole.superAdmin: return '👑';
      case UserRole.admin: return '🔴';
      case UserRole.therapist: return '🔵';
      case UserRole.editor: return '🟢';
      case UserRole.premium: return '💎';
      case UserRole.basic: return '⚪';
    }
  }

  Color get displayColor {
    switch (this) {
      case UserRole.superAdmin: return const Color(0xFFE53E3E);
      case UserRole.admin: return const Color(0xFFDC2626);
      case UserRole.therapist: return const Color(0xFF3B82F6);
      case UserRole.editor: return const Color(0xFF16A34A);
      case UserRole.premium: return const Color(0xFF8B5CF6);
      case UserRole.basic: return const Color(0xFF6B7280);
    }
  }
}

// Modelo de usuario con datos ficticios
class User {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final bool isActive;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.isActive = true,
  });
}

// Widget principal del prototipo
class UserManagementPrototype extends StatelessWidget {
  const UserManagementPrototype({super.key});

  @override
  Widget build(BuildContext context) {
    // Datos ficticios
    final List<User> users = [
      User(
        id: '1',
        name: 'María López',
        email: 'maria.lopez@ejemplo.com',
        role: UserRole.premium,
      ),
      User(
        id: '2',
        name: 'Juan García',
        email: 'juan.garcia@ejemplo.com',
        role: UserRole.basic,
      ),
      User(
        id: '3',
        name: 'Carlos Rodríguez',
        email: 'carlos.rodriguez@ejemplo.com',
        role: UserRole.therapist,
      ),
      User(
        id: '4',
        name: 'Ana Martínez',
        email: 'ana.martinez@ejemplo.com',
        role: UserRole.editor,
      ),
      User(
        id: '5',
        name: 'Luis Pérez',
        email: 'luis.perez@ejemplo.com',
        role: UserRole.admin,
      ),
      User(
        id: '6',
        name: 'Sofía Gutiérrez',
        email: 'sofia.gutierrez@ejemplo.com',
        role: UserRole.basic,
        isActive: false,
      ),
      User(
        id: '7',
        name: 'Pedro Sánchez',
        email: 'pedro.sanchez@ejemplo.com',
        role: UserRole.basic,
      ),
      User(
        id: '8',
        name: 'Laura Mendoza',
        email: 'laura.mendoza@ejemplo.com',
        role: UserRole.premium,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('👥 Gestión de Usuarios'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {}, // Solo visual
          ),
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: () {}, // Solo visual
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra de búsqueda y filtros
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    decoration: InputDecoration(
                      labelText: 'Buscar',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 1,
                  child: DropdownButtonFormField<String>(
                    value: 'all',
                    decoration: InputDecoration(
                      labelText: 'Filtro',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('Todos')),
                      DropdownMenuItem(value: 'active', child: Text('Activos')),
                      DropdownMenuItem(value: 'inactive', child: Text('Inactivos')),
                    ],
                    onChanged: (value) {}, // Solo visual
                  ),
                ),
              ],
            ),
          ),

          // Botón de acción masiva
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Aplicar cambios'),
                  onPressed: () {}, // Solo visual
                ),
              ],
            ),
          ),

          // Lista de usuarios
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: users.length,
              itemBuilder: (context, index) {
                final user = users[index];
                return _UserCard(user: user);
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Widget de tarjeta de usuario
class _UserCard extends StatelessWidget {
  final User user;

  const _UserCard({required this.user});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Foto de perfil (simulada)
            CircleAvatar(
              radius: 24,
              backgroundColor: user.role.displayColor.withOpacity(0.2),
              child: Text(
                user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                style: TextStyle(
                  color: user.role.displayColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Nombre y email
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // Selector de rol
            Expanded(
              flex: 2,
              child: _RoleDropdown(currentRole: user.role),
            ),

            // Estado
            Expanded(
              flex: 1,
              child: _StatusBadge(isActive: user.isActive),
            ),

            // Acciones
            Expanded(
              flex: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.visibility, size: 18),
                    tooltip: 'Ver perfil',
                    onPressed: () {}, // Solo visual
                  ),
                  if (!user.isActive)
                    IconButton(
                      icon: const Icon(Icons.check, size: 18, color: Colors.green),
                      tooltip: 'Activar usuario',
                      onPressed: () {}, // Solo visual
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget de dropdown de roles
class _RoleDropdown extends StatelessWidget {
  final UserRole currentRole;

  const _RoleDropdown({required this.currentRole});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<UserRole>(
          value: currentRole,
          icon: const Icon(Icons.arrow_drop_down, size: 20),
          iconSize: 24,
          elevation: 16,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.black87,
          ),
          // No hacemos nada al cambiar (solo visual)
          onChanged: (value) {},
          items: UserRole.values.map<DropdownMenuItem<UserRole>>((UserRole role) {
            return DropdownMenuItem<UserRole>(
              value: role,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(role.displayEmoji),
                  const SizedBox(width: 4),
                  Text(role.displayName),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

// Widget de badge de estado
class _StatusBadge extends StatelessWidget {
  final bool isActive;

  const _StatusBadge({required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isActive
            ? Colors.green[50]
            : Colors.red[50],
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive ? Icons.check_circle : Icons.cancel,
            size: 14,
            color: isActive ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 4),
          Text(
            isActive ? 'Activo' : 'Inactivo',
            style: TextStyle(
              fontSize: 12,
              color: isActive ? Colors.green[800] : Colors.red[800],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}