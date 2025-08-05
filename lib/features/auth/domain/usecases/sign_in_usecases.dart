import '../entities/user.dart';
import '../repositories/auth_repository.dart';

class SignInUseCase {
  final AuthRepository repository;

  SignInUseCase(this.repository);

  Future<User> call({
    required String email,
    required String password,
    required String phone,
  }) {
    return repository.signIn(email: email, password: password, phone: phone);
  }
}
