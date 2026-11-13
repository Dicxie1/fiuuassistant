import '../../domain/entities/user.dart';
import '../../domain/entities/user_creation_result.dart';
import '../../domain/entities/user_rol.dart';
import '../../domain/entities/user_status.dart';
import '../../domain/repositories/user_repository.dart';
import '../datasources/user_remote_data_source.dart';

class UserRepositoryImp implements UserRepository {
  final UserRemoteDataSource remoteDataSource;
  const UserRepositoryImp({required this.remoteDataSource});

  @override
  Stream<List<User>> watchUsers() {
    // Implementation for fetching users
    return remoteDataSource.watchUsers().map(
      (models) => models.map<User>((model) => model).toList(),
    );
  }

  @override
  Future<UserCreationResult> addUser(User user) {
    return remoteDataSource.createUser(user);
  }

  @override
  Future<void> setUserRole(String uid, UserRole role) {
    return remoteDataSource.setUserRole(uid, role);
  }

  @override
  Future<void> setUserStatus(String uid, UserStatus status) {
    return remoteDataSource.setUserStatus(uid, status);
  }

  @override
  Future<void> deleteUser(String uid) {
    return remoteDataSource.deleteUser(uid);
  }
}
