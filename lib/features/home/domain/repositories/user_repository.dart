import 'package:mride/features/home/domain/entities/user_entity.dart';

abstract class UserRepository {
  Future<UserEntity> getUserProfile();
  Future<void> logout();
}
