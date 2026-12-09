import '../entities/user.dart';
import '../repositories/auth_repository.dart';

class SignUpUseCase {
  final AuthRepository repository;

  SignUpUseCase(this.repository);

  Future<User> call({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    required String phone,
  }) {
    return repository.signUp(
      fullName: fullName,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
      phone: phone,
    );
  }
}
