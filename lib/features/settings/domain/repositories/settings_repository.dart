import '../entities/user_entity.dart';

abstract class SettingsRepository {
  Future<SettingsUserProfile> getUserProfile();
  Future<List<SavedPlace>> getSavedPlaces();
  Future<void> updateProfile({required String name, required String email});
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<String> requestPhoneUpdate({required String newPhone});
  Future<void> confirmPhoneUpdate({
    required String newPhone,
    required String verificationCode,
  });
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
  });
  Future<void> logout();
  Future<void> logoutAll();
}
