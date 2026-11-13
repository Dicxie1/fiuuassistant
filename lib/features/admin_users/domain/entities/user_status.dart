enum UserStatus {
  active('active', 'Activo'),
  disabled('disabled', 'Inactivo');

  const UserStatus(this.firestoreValue, this.label);
  final String firestoreValue;
  final String label;

  static UserStatus fromFirestore(Object? value) {
    final normalize = value?.toString().trim().toLowerCase();
    for (final status in UserStatus.values) {
      if (status.firestoreValue == normalize) {
        return status;
      }
    }
    return UserStatus.active;
  }
}
