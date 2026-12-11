class SignInRequestModel {
  final String email;
  final String password;
  final String? phone;

  SignInRequestModel({required this.email, required this.password, this.phone});

  Map<String, dynamic> toJson() {
    final number = phone?.trim();
    return {
      'email': email,
      'password': password,
      if (number != null && number.isNotEmpty) 'phone': number,
    };
  }
}

class SignUpRequestModel {
  final String fullName;
  final String email;
  final String password;
  final String confirmPassword;
  final String? phone;

  SignUpRequestModel({
    required this.fullName,
    required this.email,
    required this.password,
    required this.confirmPassword,
    this.phone,
  });

  Map<String, dynamic> toJson() {
    final number = phone?.trim();
    return {
      'full_name': fullName,
      'email': email,
      'password': password,
      'confirm_password': confirmPassword,
      if (number != null && number.isNotEmpty) 'phone': number,
    };
  }
}
