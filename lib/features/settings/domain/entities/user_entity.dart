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
    latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
    longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
    address: json['address'] as String?,
  );
}

class SavedPlace {
  final String id;
  final String label;
  final String address;

  const SavedPlace({
    required this.id,
    required this.label,
    required this.address,
  });

  factory SavedPlace.fromJson(Map<String, dynamic> json) {
    return SavedPlace(
      id: json['id']?.toString() ?? '',
      label:
          (json['label'] as String?) ??
          (json['name'] as String?) ??
          'Saved place',
      address:
          (json['formatted_address'] as String?) ??
          (json['address'] as String?) ??
          '',
    );
  }
}

class SettingsUserProfile extends UserEntity {
  final String? phone;
  final String? address;
  final String? avatarUrl;
  final bool emailVerified;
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
    this.avatarUrl,
    this.emailVerified = false,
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
      name: (json['full_name'] as String?) ?? (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      emailVerified: json['email_verified'] == true,
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      updatedAt:
          DateTime.tryParse((json['updated_at'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    final json = super.toJson();
    json.addAll({
      'phone': phone,
      'address': address,
      'avatar_url': avatarUrl,
      'email_verified': emailVerified,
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
    String? avatarUrl,
    bool? emailVerified,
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
      avatarUrl: avatarUrl ?? this.avatarUrl,
      emailVerified: emailVerified ?? this.emailVerified,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
