import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/user_entity.dart';
import 'package:mride/features/settings/domain/repositories/settings_repository.dart';

abstract class SettingsState {}

class SettingsLoading extends SettingsState {}

class SettingsLoaded extends SettingsState {
  final SettingsUserProfile user;
  SettingsLoaded(this.user);
}

class SettingsError extends SettingsState {
  final String message;
  SettingsError(this.message);
}

class ProfileUpdateSuccess extends SettingsState {}

class PasswordUpdateSuccess extends SettingsState {}

class PhoneVerificationSent extends SettingsState {
  final String message;
  PhoneVerificationSent(this.message);
}

class PhoneUpdateSuccess extends SettingsState {}

class LocationUpdateSuccess extends SettingsState {}

class SettingsCubit extends Cubit<SettingsState> {
  final SettingsRepository _settingsRepository;

  SettingsCubit(this._settingsRepository) : super(SettingsLoading());

  Future<void> loadUserProfile() async {
    try {
      emit(SettingsLoading());
      final user = await _settingsRepository.getUserProfile();
      emit(SettingsLoaded(user));
    } catch (e) {
      emit(SettingsError(e.toString()));
    }
  }

  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    try {
      final currentState = state;
      if (currentState is! SettingsLoaded) return;

      await _settingsRepository.updateProfile(name: name, email: email);

      await loadUserProfile();

      emit(ProfileUpdateSuccess());

      final updatedUser = await _settingsRepository.getUserProfile();
      emit(SettingsLoaded(updatedUser));
    } catch (e) {
      emit(SettingsError(e.toString()));

      final currentState = state;
      if (currentState is SettingsError) {
        await loadUserProfile();
      }
    }
  }

  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _settingsRepository.updatePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

      emit(PasswordUpdateSuccess());

      await loadUserProfile();
    } catch (e) {
      emit(SettingsError(e.toString()));

      await loadUserProfile();
    }
  }

  Future<void> requestPhoneUpdate({required String newPhone}) async {
    try {
      final message = await _settingsRepository.requestPhoneUpdate(
        newPhone: newPhone,
      );
      emit(PhoneVerificationSent(message));
    } catch (e) {
      emit(SettingsError(e.toString()));
      await loadUserProfile();
    }
  }

  Future<void> confirmPhoneUpdate({
    required String newPhone,
    required String verificationCode,
  }) async {
    try {
      await _settingsRepository.confirmPhoneUpdate(
        newPhone: newPhone,
        verificationCode: verificationCode,
      );

      emit(PhoneUpdateSuccess());

      await loadUserProfile();
    } catch (e) {
      emit(SettingsError(e.toString()));
      await loadUserProfile();
    }
  }

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    try {
      await _settingsRepository.updateLocation(
        latitude: latitude,
        longitude: longitude,
      );

      emit(LocationUpdateSuccess());

      await loadUserProfile();
    } catch (e) {
      emit(SettingsError(e.toString()));
      await loadUserProfile();
    }
  }
}
