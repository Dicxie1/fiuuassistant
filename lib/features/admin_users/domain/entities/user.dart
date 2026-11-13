import 'user_rol.dart';
import 'user_status.dart';

class User {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final UserRole role;
  final UserStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  // Constructor
  const User({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.role,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });
}
