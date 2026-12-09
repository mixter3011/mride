import 'package:mride/features/home/domain/entities/user_entity.dart';

class Location {
  final double latitude;
  final double longitude;
  final String? address;

  const Location({
    required this.latitude,
    required this.longitude,
    this.address,
  });

  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'address': address,
  };

  factory Location.fromJson(Map<String, dynamic> json) => Location(
    latitude: json['latitude']?.toDouble() ?? 0.0,
    longitude: json['longitude']?.toDouble() ?? 0.0,
    address: json['address'] as String?,
  );
}

class SettingsUserProfile extends UserEntity {
  final String? phone;
  final String? address;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SettingsUserProfile({
    required super.id,
    required super.name,
    required super.email,
    super.latitude,
    super.longitude,
    this.phone,
    this.address,
    required this.createdAt,
    required this.updatedAt,
  });

  Location? get location {
    if (latitude != null && longitude != null) {
      return Location(
        latitude: latitude!,
        longitude: longitude!,
        address: address,
      );
    }
    return null;
  }

  factory SettingsUserProfile.fromJson(Map<String, dynamic> json) {
    return SettingsUserProfile(
      id: json['id'].toString(),
      name: json['full_name'] as String,
      email: json['email'] as String,
      latitude: json['latitude']?.toDouble(),
      longitude: json['longitude']?.toDouble(),
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    final json = super.toJson();
    json.addAll({
      'phone': phone,
      'address': address,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    });
    return json;
  }

  SettingsUserProfile copyWith({
    String? id,
    String? name,
    String? email,
    double? latitude,
    double? longitude,
    String? phone,
    String? address,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SettingsUserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
