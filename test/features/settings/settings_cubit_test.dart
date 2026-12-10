import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/settings/domain/entities/user_entity.dart';
import 'package:mride/features/settings/domain/repositories/settings_repository.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:mride/shared/themes/theme_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSettingsRepository implements SettingsRepository {
  _FakeSettingsRepository({this.savedPlaces = const []});

  final List<SavedPlace> savedPlaces;
  bool loggedOut = false;
  bool loggedOutAll = false;

  @override
  Future<SettingsUserProfile> getUserProfile() async {
    return SettingsUserProfile(
      id: '1',
      name: 'Dr. Sabyasachi C.',
      email: 'sabyasachi@mriu.edu.in',
      phone: '+919876543210',
      emailVerified: true,
      createdAt: DateTime.utc(2025, 1, 1),
      updatedAt: DateTime.utc(2025, 1, 1),
    );
  }

  @override
  Future<List<SavedPlace>> getSavedPlaces() async => savedPlaces;

  @override
  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {}

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<String> requestPhoneUpdate({required String newPhone}) async => 'Sent';

  @override
  Future<void> confirmPhoneUpdate({
    required String newPhone,
    required String verificationCode,
  }) async {}

  @override
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
  }) async {}

  @override
  Future<void> logout() async {
    loggedOut = true;
  }

  @override
  Future<void> logoutAll() async {
    loggedOutAll = true;
  }
}

void main() {
  group('ThemeCubit', () {
    test('persists and restores dark and light mode choices', () async {
      SharedPreferences.setMockInitialValues({});
      final cubit = ThemeCubit();
      addTearDown(cubit.close);

      expect(cubit.state, ThemeMode.light);
      await cubit.setDarkMode(true);
      expect(cubit.state, ThemeMode.dark);

      final restored = ThemeCubit();
      addTearDown(restored.close);
      await restored.load();
      expect(restored.state, ThemeMode.dark);
    });
  });

  group('SettingsCubit', () {
    test(
      'loads profile with saved places and supports logout and logoutAll',
      () async {
        final repo = _FakeSettingsRepository(
          savedPlaces: const [
            SavedPlace(
              id: 'p1',
              label: 'Home',
              address: 'Sector 31, Faridabad, Haryana',
            ),
          ],
        );
        final cubit = SettingsCubit(repo);
        addTearDown(cubit.close);

        await cubit.loadUserProfile();
        final loaded = cubit.state as SettingsLoaded;
        expect(loaded.user.name, 'Dr. Sabyasachi C.');
        expect(loaded.savedPlaces.length, 1);
        expect(
          loaded.savedPlaces.first.address,
          'Sector 31, Faridabad, Haryana',
        );

        await cubit.logout();
        expect(repo.loggedOut, isTrue);
        expect(cubit.state, isA<SettingsLoggedOut>());

        await cubit.logoutAll();
        expect(repo.loggedOutAll, isTrue);
      },
    );
  });
}
