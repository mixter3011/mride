class User {
  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final double? latitude;
  final double? longitude;
  final bool phoneVerified;

  User({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.latitude,
    this.longitude,
    required this.phoneVerified,
  });
}
