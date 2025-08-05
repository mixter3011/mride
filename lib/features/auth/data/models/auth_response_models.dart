import 'user_model.dart';

class AuthResponseModel {
  final String token;
  final String refreshToken;
  final UserModel user;

  AuthResponseModel({
    required this.token,
    required this.refreshToken,
    required this.user,
  });

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'];
    return AuthResponseModel(
      token: data['token'],
      refreshToken: data['refresh_token'],
      user: UserModel.fromJson(data['user']),
    );
  }
}
