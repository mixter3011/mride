import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/settings/domain/entities/user_entity.dart';
import 'package:mride/features/settings/domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final DioClient _dioClient;

  SettingsRepositoryImpl(this._dioClient);

  @override
  Future<SettingsUserProfile> getUserProfile() async {
    try {
      final response = await _dioClient.get('/me');
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        final payload = data['data'] as Map<String, dynamic>?;
        if (payload != null) {
          final userJson = payload['user'] is Map<String, dynamic>
              ? payload['user'] as Map<String, dynamic>
              : payload;
          return SettingsUserProfile.fromJson(userJson);
        }
      }
      throw Exception('Failed to load user profile');
    } catch (_) {
      final fallback = await _dioClient.get('/auth/profile');
      if (fallback.statusCode == 200 && fallback.data != null) {
        final data = fallback.data as Map<String, dynamic>;
        if (data['data'] != null) {
          return SettingsUserProfile.fromJson(
            data['data'] as Map<String, dynamic>,
          );
        }
      }
      throw Exception('Failed to load user profile');
    }
  }

  @override
  Future<List<SavedPlace>> getSavedPlaces() async {
    try {
      final response = await _dioClient.get('/places/saved');
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        final rawList = response.data['data'] as List<dynamic>? ?? const [];
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(SavedPlace.fromJson)
            .where((place) => place.address.isNotEmpty)
            .toList(growable: false);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    final response = await _dioClient.put(
      '/update/profile',
      data: {'name': name, 'email': email},
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to update profile');
    }
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _dioClient.put(
      '/update/password',
      data: {'current_password': currentPassword, 'new_password': newPassword},
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to update password');
    }
  }

  @override
  Future<String> requestPhoneUpdate({required String newPhone}) async {
    final response = await _dioClient.post(
      '/update/phone/request-update',
      data: {'phone': newPhone},
    );
    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      return (data['message'] as String?) ??
          'Verification code sent to your phone';
    }
    throw Exception('Failed to request phone update');
  }

  @override
  Future<void> confirmPhoneUpdate({
    required String newPhone,
    required String verificationCode,
  }) async {
    final response = await _dioClient.post(
      '/update/phone/confirm-update',
      data: {'phone': newPhone, 'verification_code': verificationCode},
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to confirm phone update');
    }
  }

  @override
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    final response = await _dioClient.put(
      '/update/location',
      data: {'latitude': latitude, 'longitude': longitude},
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to update location');
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _dioClient.post('/auth/logout');
    } finally {
      await _dioClient.clearTokens();
    }
  }

  @override
  Future<void> logoutAll() async {
    try {
      await _dioClient.post('/auth/logout-all');
    } finally {
      await _dioClient.clearTokens();
    }
  }
}
