import '../entities/user.dart';

abstract class AuthRepository {
  Future<User> signIn({
    required String email,
    required String password,
    required String phone,
  });

  Future<User> signUp({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    required String phone,
  });

  Future<void> updateLocation(double latitude, double longitude);
}
