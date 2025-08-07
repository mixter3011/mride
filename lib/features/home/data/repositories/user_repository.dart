import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/home/data/datasources/user_local_datasource.dart';

class UserRepositoryImpl implements UserRepository {
  final DioClient _dioClient;
  final UserLocalDataSource _localDataSource;

  UserRepositoryImpl(this._dioClient, this._localDataSource);

  @override
  Future<UserEntity> getUserProfile() async {
    try {
      final cachedUser = await _localDataSource.getCachedUser();
      if (cachedUser != null) {
        return cachedUser;
      }

      final response = await _dioClient.get('/auth/profile');
      final userData = response.data['data'];

      final user = UserEntity(
        id: userData['id'].toString(),
        name: userData['full_name'],
        email: userData['email'],
        latitude: userData['latitude']?.toDouble(),
        longitude: userData['longitude']?.toDouble(),
      );

      await _localDataSource.cacheUser(user);

      return user;
    } catch (e) {
      final cachedUser = await _localDataSource.getCachedUser();
      if (cachedUser != null) {
        return cachedUser;
      }
      throw Exception('Failed to load user profile: $e');
    }
  }

  @override
  Future<void> logout() async {
    await _dioClient.clearToken();
    await _dioClient.clearRefreshToken();
    await _localDataSource.clearCache();
  }
}
