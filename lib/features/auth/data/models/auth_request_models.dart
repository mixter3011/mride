class SignInRequestModel {
  final String email;
  final String password;
  final String phone;

  SignInRequestModel({
    required this.email,
    required this.password,
    required this.phone,
  });

  Map<String, dynamic> toJson() => {
    'email': email,
    'password': password,
    'phone': phone,
  };
}

class SignUpRequestModel {
  final String fullName;
  final String email;
  final String password;
  final String confirmPassword;
  final String phone;

  SignUpRequestModel({
    required this.fullName,
    required this.email,
    required this.password,
    required this.confirmPassword,
    required this.phone,
  });

  Map<String, dynamic> toJson() => {
    'full_name': fullName,
    'email': email,
    'password': password,
    'confirm_password': confirmPassword,
    'phone': phone,
  };
}
