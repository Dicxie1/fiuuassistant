import '../entities/user.dart';
import '../entities/user_creation_result.dart';
import '../entities/user_rol.dart';
import '../entities/user_status.dart';

abstract class UserRepository {
  Stream<List<User>> watchUsers();
  Future<UserCreationResult> addUser(User user);
  Future<void> setUserRole(String uid, UserRole role);
  Future<void> setUserStatus(String uid, UserStatus status);
  Future<void> deleteUser(String uid);
}
