import '../../domain/entities/user_entity.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/settings/domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final DioClient _dioClient;

  SettingsRepositoryImpl(this._dioClient);

  @override
  Future<SettingsUserProfile> getUserProfile() async {
    try {
      final response = await _dioClient.get('/auth/profile');

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        if (data['data'] != null) {
          return SettingsUserProfile.fromJson(
            data['data'] as Map<String, dynamic>,
          );
        }
      }

      throw Exception('Failed to load user profile');
    } catch (e) {
      throw Exception('Failed to load user profile: ${e.toString()}');
    }
  }

  @override
  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    try {
      final response = await _dioClient.put(
        '/update/profile',
        data: {'name': name, 'email': email},
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to update profile');
      }
    } catch (e) {
      throw Exception('Failed to update profile: ${e.toString()}');
    }
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _dioClient.put(
        '/update/password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to update password');
      }
    } catch (e) {
      throw Exception('Failed to update password: ${e.toString()}');
    }
  }

  @override
  Future<String> requestPhoneUpdate({required String newPhone}) async {
    try {
      final response = await _dioClient.post(
        '/update/phone/request-update',
        data: {'phone': newPhone},
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        return data['message'] ?? 'Verification code sent to your phone';
      }

      throw Exception('Failed to request phone update');
    } catch (e) {
      throw Exception('Failed to request phone update: ${e.toString()}');
    }
  }

  @override
  Future<void> confirmPhoneUpdate({
    required String newPhone,
    required String verificationCode,
  }) async {
    try {
      final response = await _dioClient.post(
        '/update/phone/confirm-update',
        data: {'phone': newPhone, 'verification_code': verificationCode},
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to confirm phone update');
      }
    } catch (e) {
      throw Exception('Failed to confirm phone update: ${e.toString()}');
    }
  }

  @override
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await _dioClient.put(
        '/update/location',
        data: {'latitude': latitude, 'longitude': longitude},
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to update location');
      }
    } catch (e) {
      throw Exception('Failed to update location: ${e.toString()}');
    }
  }
}
