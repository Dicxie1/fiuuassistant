import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:flutter/material.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_rol.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_status.dart';
import 'package:fiuuassistant/features/admin_users/domain/repositories/user_repository.dart';

class AdminUsersScreen extends StatefulWidget {
  final UserRepository repository;

  const AdminUsersScreen({super.key, required this.repository});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  late Stream<List<User>> _usersStream;
  String _searchQuery = '';
  String _roleFilter = 'all';
  String _statusFilter = 'all';
  final Set<String> _busyUserIds = {};

  @override
  void initState() {
    super.initState();
    _usersStream = widget.repository.watchUsers();
  }

  @override
  void didUpdateWidget(covariant AdminUsersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      _usersStream = widget.repository.watchUsers();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _retryLoading() {
    setState(() {
      _usersStream = widget.repository.watchUsers();
    });
  }

  List<User> _filterUsers(List<User> users) {
    final filtered = users.where((user) {
      final query = _searchQuery.trim().toLowerCase();
      final matchesSearch =
          query.isEmpty ||
          user.displayName.toLowerCase().contains(query) ||
          user.email.toLowerCase().contains(query);
      final matchesRole =
          _roleFilter == 'all' || user.role.firestoreValue == _roleFilter;
      final matchesStatus =
          _statusFilter == 'all' || user.status.firestoreValue == _statusFilter;
      return matchesSearch && matchesRole && matchesStatus;
    }).toList();

    filtered.sort(
      (a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
    );
    return filtered;
  }

  bool _canManage(User user) {
    final currentUid = auth.FirebaseAuth.instance.currentUser?.uid;
    return user.role != UserRole.admin && user.uid != currentUid;
  }

  Future<void> _changeRole(User user, UserRole? role) async {
    if (role == null || role == user.role || !_canManage(user)) return;
    await _runUserAction(
      user,
      () => widget.repository.setUserRole(user.uid, role),
      'Rol actualizado a ${role.label.toLowerCase()}.',
    );
  }

  Future<void> _confirmStatusChange(User user) async {
    if (!_canManage(user) || _busyUserIds.contains(user.uid)) return;

    final nextStatus = user.status == UserStatus.active
        ? UserStatus.disabled
        : UserStatus.active;
    final isDisabling = nextStatus == UserStatus.disabled;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isDisabling ? 'Desactivar usuario' : 'Activar usuario'),
        content: Text(
          isDisabling
              ? '¿Deseas desactivar a ${user.displayName}? No podrá seguir usando la cuenta.'
              : '¿Deseas volver a activar la cuenta de ${user.displayName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isDisabling ? 'Desactivar' : 'Activar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _runUserAction(
      user,
      () => widget.repository.setUserStatus(user.uid, nextStatus),
      isDisabling ? 'Usuario desactivado.' : 'Usuario activado.',
    );
  }

  Future<void> _runUserAction(
    User user,
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _busyUserIds.add(user.uid));
    try {
      await action();
      if (!mounted) return;
      _showMessage(successMessage);
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'No se pudo actualizar a ${user.displayName}: $error',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(user.uid));
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
        ),
      );
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _roleFilter = 'all';
      _statusFilter = 'all';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFilters(),
          const SizedBox(height: 20),
          Expanded(
            child: StreamBuilder<List<User>>(
              stream: _usersStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Cargando usuarios...'),
                      ],
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return _buildError(snapshot.error);
                }

                final users = snapshot.data ?? const <User>[];
                if (users.isEmpty) {
                  return _buildEmpty(
                    icon: Icons.group_off_outlined,
                    title: 'No hay usuarios registrados',
                    message: 'Cuando haya usuarios, aparecerán en esta lista.',
                  );
                }

                final filteredUsers = _filterUsers(users);
                if (filteredUsers.isEmpty) {
                  return _buildEmpty(
                    icon: Icons.search_off,
                    title: 'No se encontraron resultados',
                    message: 'Prueba con otro texto o cambia los filtros.',
                    action: TextButton.icon(
                      onPressed: _clearFilters,
                      icon: const Icon(Icons.filter_alt_off),
                      label: const Text('Limpiar filtros'),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        '${filteredUsers.length} de ${users.length} usuarios',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        itemCount: filteredUsers.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) =>
                            _buildUserCard(filteredUsers[index]),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        final search = SizedBox(
          width: compact ? double.infinity : 390,
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: InputDecoration(
              labelText: 'Buscar por nombre o correo',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.white,
            ),
          ),
        );

        final roleFilter = SizedBox(
          width: compact ? double.infinity : 190,
          child: DropdownButtonFormField<String>(
            key: ValueKey(_roleFilter),
            initialValue: _roleFilter,
            decoration: InputDecoration(
              labelText: 'Rol',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.white,
            ),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('Todos los roles'),
              ),
              ...UserRole.values.map(
                (role) => DropdownMenuItem(
                  value: role.firestoreValue,
                  child: Text(role.label),
                ),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _roleFilter = value);
            },
          ),
        );

        final statusFilter = SizedBox(
          width: compact ? double.infinity : 190,
          child: DropdownButtonFormField<String>(
            key: ValueKey(_statusFilter),
            initialValue: _statusFilter,
            decoration: InputDecoration(
              labelText: 'Estado',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.white,
            ),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('Todos los estados')),
              DropdownMenuItem(value: 'active', child: Text('Activo')),
              DropdownMenuItem(value: 'disabled', child: Text('Inactivo')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _statusFilter = value);
            },
          ),
        );

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [search, roleFilter, statusFilter],
        );
      },
    );
  }

  Widget _buildError(Object? error) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: Colors.red.shade400,
            ),
            const SizedBox(height: 12),
            const Text(
              'No se pudieron cargar los usuarios.',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              error?.toString() ?? 'Ocurrió un error desconocido.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _retryLoading,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty({
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 52, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 8), action],
        ],
      ),
    );
  }

  Widget _buildUserCard(User user) {
    final isBusy = _busyUserIds.contains(user.uid);
    final canManage = _canManage(user);
    final isAdmin = user.role == UserRole.admin;
    final roleColor = isAdmin ? Colors.deepPurple : Colors.indigo;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 23,
                  backgroundColor: roleColor.withValues(alpha: 0.10),
                  child: Text(
                    user.displayName.trim().isEmpty
                        ? '?'
                        : user.displayName.trim()[0].toUpperCase(),
                    style: TextStyle(
                      color: roleColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName.trim().isEmpty
                            ? 'Sin nombre'
                            : user.displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        user.email.isEmpty ? 'Sin correo' : user.email,
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                _StatusBadge(status: user.status),
              ],
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Rol: '),
                    if (isAdmin)
                      Chip(
                        avatar: const Icon(Icons.shield, size: 17),
                        label: Text(user.role.label),
                        visualDensity: VisualDensity.compact,
                      )
                    else
                      Container(
                        width: 175,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<UserRole>(
                            value: user.role,
                            isExpanded: true,
                            items: UserRole.values
                                .where((role) => role != UserRole.admin)
                                .map(
                                  (role) => DropdownMenuItem(
                                    value: role,
                                    child: Text(role.label),
                                  ),
                                )
                                .toList(),
                            onChanged: !canManage || isBusy
                                ? null
                                : (role) => _changeRole(user, role),
                          ),
                        ),
                      ),
                  ],
                ),
                if (!canManage)
                  Text(
                    isAdmin
                        ? 'Cuenta administrativa protegida'
                        : 'No puedes modificar tu propia cuenta',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                if (isBusy)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: canManage
                        ? () => _confirmStatusChange(user)
                        : null,
                    icon: Icon(
                      user.status == UserStatus.active
                          ? Icons.person_off_outlined
                          : Icons.person_outline,
                    ),
                    label: Text(
                      user.status == UserStatus.active
                          ? 'Desactivar'
                          : 'Activar',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final UserStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final active = status == UserStatus.active;
    final color = active ? Colors.green : Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_circle : Icons.cancel,
            size: 15,
            color: color.shade700,
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              color: color.shade800,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
