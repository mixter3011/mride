class UserEntity {
  final String id;
  final String name;
  final String email;
  final double? latitude;
  final double? longitude;

  const UserEntity({
    required this.id,
    required this.name,
    required this.email,
    this.latitude,
    this.longitude,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory UserEntity.fromJson(Map<String, dynamic> json) => UserEntity(
    id: json['id'],
    name: json['name'],
    email: json['email'],
    latitude: json['latitude']?.toDouble(),
    longitude: json['longitude']?.toDouble(),
  );
}
