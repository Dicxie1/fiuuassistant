enum UserRole {
  admin('admin', 'Admin'),
  editor('editor', 'Editor'),
  user('user', 'Usuarios');

  const UserRole(this.firestoreValue, this.label);

  final String firestoreValue;
  final String label;

  static UserRole fromFirebasestore(Object? value) {
    final normalized = value?.toString().trim().toLowerCase();
    for (final role in UserRole.values) {
      if (role.firestoreValue == normalized) {
        return role;
      }
    }
    return UserRole.user;
  }
}
