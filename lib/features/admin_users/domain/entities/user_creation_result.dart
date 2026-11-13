class UserCreationResult {
  final String uid;
  final String passwordResetLink;

  const UserCreationResult({
    required this.uid,
    required this.passwordResetLink,
  });
}
