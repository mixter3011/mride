import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/settings/domain/entities/user_entity.dart';
import 'package:mride/features/settings/domain/repositories/settings_repository.dart';

abstract class SettingsState {}

class SettingsLoading extends SettingsState {}

class SettingsLoaded extends SettingsState {
  final SettingsUserProfile user;
  final List<SavedPlace> savedPlaces;

  SettingsLoaded(this.user, {this.savedPlaces = const []});
}

class SettingsError extends SettingsState {
  final String message;
  SettingsError(this.message);
}

class SettingsLoggedOut extends SettingsState {}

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
      final savedPlaces = await _settingsRepository.getSavedPlaces();
      if (!isClosed) {
        emit(SettingsLoaded(user, savedPlaces: savedPlaces));
      }
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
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
      if (!isClosed) {
        emit(ProfileUpdateSuccess());
      }
      await loadUserProfile();
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
      await loadUserProfile();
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
      if (!isClosed) {
        emit(PasswordUpdateSuccess());
      }
      await loadUserProfile();
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
      await loadUserProfile();
    }
  }

  Future<void> requestPhoneUpdate({required String newPhone}) async {
    try {
      final message = await _settingsRepository.requestPhoneUpdate(
        newPhone: newPhone,
      );
      if (!isClosed) {
        emit(PhoneVerificationSent(message));
      }
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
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
      if (!isClosed) {
        emit(PhoneUpdateSuccess());
      }
      await loadUserProfile();
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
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
      if (!isClosed) {
        emit(LocationUpdateSuccess());
      }
      await loadUserProfile();
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
      await loadUserProfile();
    }
  }

  Future<void> logout() async {
    try {
      await _settingsRepository.logout();
      if (!isClosed) {
        emit(SettingsLoggedOut());
      }
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
    }
  }

  Future<void> logoutAll() async {
    try {
      await _settingsRepository.logoutAll();
      if (!isClosed) {
        emit(SettingsLoggedOut());
      }
    } catch (e) {
      if (!isClosed) {
        emit(SettingsError(_friendlyError(e)));
      }
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('network') ||
        text.contains('offline')) {
      return 'You are offline. Reconnect to book or message.';
    }
    return 'Could not update your profile right now. Please try again.';
  }
}
