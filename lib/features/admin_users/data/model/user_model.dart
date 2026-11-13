import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_rol.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_status.dart';

class UserModel extends User {
  // Constructor
  const UserModel({
    required super.uid,
    required super.displayName,
    required super.email,
    required super.role,
    required super.status,
    super.photoUrl,
    super.createdAt,
    super.updatedAt,
  });

  // Factory method to create a UserModel from a map (e.g., from Firestore)
  factory UserModel.fromMap({required String uid ,  required Map<String, dynamic> map}) {
    return UserModel(
      uid: uid,
      displayName: map['displayName'] as String? ?? '',
      email: map['email'] as String? ?? '',
      photoUrl: map['photoUrl'] as String? ?? '',
      role: UserRole.fromFirebasestore(map['role']),
      status: UserStatus.fromFirestore(map['status']),
      createdAt: _readDate(map['createdAt']),
      updatedAt: _readDate(map['updatedAt']),
    );
  }

  // Method to convert a UserModel to a map (e.g., for Firestore)
  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'role': role.firestoreValue,
      'status': status.firestoreValue,
      'createdAt': createdAt == null
      ?null
      : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null
       ?null
       : Timestamp.fromDate(updatedAt!),
    };
  }

  // Data reader
  static DateTime? _readDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
