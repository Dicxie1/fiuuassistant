import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fiuuassistant/features/admin_users/data/model/user_model.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_creation_result.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_rol.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_status.dart';

class UserRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseFunctions functions;

  UserRemoteDataSource({required this.firestore, FirebaseFunctions? functions})
    : functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  Stream<List<UserModel>> watchUsers() {
    return firestore.collection('users').snapshots().map((snapshot) {
      return snapshot.docs.map((document) {
        return UserModel.fromMap(uid: document.id, map: document.data());
      }).toList();
    });
  }

  Future<UserCreationResult> createUser(User user) async {
    if (user.role == UserRole.admin) {
      throw ArgumentError(
        'El rol admin se asigna únicamente mediante bootstrap confiable.',
      );
    }
    final result = await functions.httpsCallable('adminCreateUser').call({
      'email': user.email,
      'displayName': user.displayName,
      'role': user.role.firestoreValue,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    return UserCreationResult(
      uid: data['uid'] as String,
      passwordResetLink: data['passwordResetLink'] as String,
    );
  }

  Future<void> setUserRole(String uid, UserRole role) async {
    if (role == UserRole.admin) {
      throw ArgumentError(
        'El rol admin se asigna únicamente mediante bootstrap confiable.',
      );
    }
    await functions.httpsCallable('adminSetUserRole').call({
      'uid': uid,
      'role': role.firestoreValue,
    });
  }

  Future<void> setUserStatus(String uid, UserStatus status) async {
    await functions.httpsCallable('adminSetUserStatus').call({
      'uid': uid,
      'status': status.firestoreValue,
    });
  }

  Future<void> deleteUser(String uid) async {
    await functions.httpsCallable('adminDeleteUser').call({'uid': uid});
  }

}
