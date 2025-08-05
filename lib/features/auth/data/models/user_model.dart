import '../../domain/entities/user.dart';

class UserModel {
  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final double? latitude;
  final double? longitude;
  final bool? phoneVerified;

  UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.latitude,
    this.longitude,
    this.phoneVerified,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'],
      fullName: json['full_name'],
      email: json['email'],
      phone: json['phone'],
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      phoneVerified: json['phone_verified'] ?? false,
    );
  }

  User toEntity() {
    return User(
      id: id,
      fullName: fullName,
      email: email,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
      phoneVerified: phoneVerified ?? false,
    );
  }
}
