import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/settings/domain/entities/user_entity.dart';
import 'package:mride/features/settings/domain/repositories/settings_repository.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:mride/features/settings/presentation/profile_screen.dart';
import 'package:mride/features/settings/presentation/settings_screen.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/themes/theme_cubit.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSettingsRepository implements SettingsRepository {
  _FakeSettingsRepository({this.savedPlaces = const []});

  final List<SavedPlace> savedPlaces;
  String? updatedName;
  String? updatedEmail;
  bool loggedOut = false;
  bool loggedOutAll = false;

  @override
  Future<SettingsUserProfile> getUserProfile() async => SettingsUserProfile(
    id: '1',
    name: 'Dr. Sabyasachi C.',
    email: 'sabyasachi@mriu.edu.in',
    phone: '+919876543210',
    latitude: 28.451234,
    longitude: 77.289876,
    emailVerified: true,
    createdAt: DateTime.utc(2025, 1, 1),
    updatedAt: DateTime.utc(2025, 1, 1),
  );

  @override
  Future<List<SavedPlace>> getSavedPlaces() async => savedPlaces;

  @override
  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    updatedName = name;
    updatedEmail = email;
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<String> requestPhoneUpdate({required String newPhone}) async =>
      'Code sent';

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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ProfileScreen', () {
    testWidgets(
      'shows verified badge, saved addresses (no raw coords), theme switch, and hides unsupported items',
      (tester) async {
        final repo = _FakeSettingsRepository(
          savedPlaces: const [
            SavedPlace(
              id: '1',
              label: 'Home',
              address: 'Sector 31, Faridabad, Haryana',
            ),
            SavedPlace(
              id: '2',
              label: 'Campus',
              address: 'MRIIRS Main Gate, Sector 43',
            ),
          ],
        );
        final settingsCubit = SettingsCubit(repo);
        final themeCubit = ThemeCubit();
        addTearDown(settingsCubit.close);
        addTearDown(themeCubit.close);

        var didOpenSettings = false;
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ThemeCubit>.value(value: themeCubit),
              BlocProvider<SettingsCubit>.value(value: settingsCubit),
            ],
            child: BlocBuilder<ThemeCubit, ThemeMode>(
              builder: (context, mode) => ShadApp(
                theme: lightShadTheme,
                darkTheme: darkShadTheme,
                themeMode: mode,
                home: ProfileScreen(
                  onEditProfile: () => didOpenSettings = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dr. Sabyasachi C.'), findsOneWidget);
        expect(find.text('sabyasachi@mriu.edu.in'), findsOneWidget);
        expect(find.text('Verified faculty'), findsOneWidget);
        expect(find.text('Recurring rides'), findsOneWidget);
        expect(find.text('Sector 31, Faridabad, Haryana'), findsOneWidget);
        expect(find.text('MRIIRS Main Gate, Sector 43'), findsOneWidget);

        // Never show raw coordinates or hidden unsupported controls
        expect(find.textContaining('28.451'), findsNothing);
        expect(find.textContaining('77.289'), findsNothing);
        expect(find.text('Delete account'), findsNothing);
        expect(find.text('Notification preferences'), findsNothing);
        expect(find.text('Privacy & SOS contacts'), findsNothing);
        expect(find.textContaining('4.9'), findsNothing);

        // Toggle dark theme live
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(themeCubit.state, ThemeMode.dark);

        await tester.scrollUntilVisible(find.text('Account settings'), 200);
        await tester.tap(find.text('Account settings'));
        expect(didOpenSettings, isTrue);
        expect(find.text('Log out', skipOffstage: false), findsNothing);
        expect(
          find.text('Log out of all devices', skipOffstage: false),
          findsNothing,
        );
      },
    );
  });

  group('SettingsScreen', () {
    for (final allDevices in [false, true]) {
      testWidgets(
        allDevices
            ? 'logs out all devices after confirmation and opens sign-in'
            : 'logs out the current device and opens sign-in',
        (tester) async {
          final repo = _FakeSettingsRepository();
          final cubit = SettingsCubit(repo);
          addTearDown(cubit.close);
          final router = AppRouter.createRouter(
            initialLocation: AppRouter.settings,
            topLevelOverrides: {
              AppRouter.settings: (_, _) => BlocProvider.value(
                value: cubit,
                child: const SettingsScreen(),
              ),
              '/sign-in': (_, _) => const Scaffold(body: Text('Sign-in page')),
            },
          );
          addTearDown(router.dispose);
          await tester.pumpWidget(
            ShadApp.router(theme: lightShadTheme, routerConfig: router),
          );
          await tester.pumpAndSettle();

          final action = find.text(
            allDevices ? 'Log out of all devices' : 'Log out',
          );
          await tester.scrollUntilVisible(
            action,
            200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(action);
          await tester.pumpAndSettle();
          await tester.tap(action);
          await tester.pumpAndSettle();
          if (allDevices) {
            expect(find.text('Log out of all devices?'), findsOneWidget);
            expect(repo.loggedOutAll, isFalse);
            await tester.tap(find.text('Log out all'));
            await tester.pumpAndSettle();
          }
          expect(repo.loggedOut, !allDevices);
          expect(repo.loggedOutAll, allDevices);
          expect(find.text('Sign-in page'), findsOneWidget);
        },
      );
    }

    testWidgets('edits profile name and email without unsupported tabs', (
      tester,
    ) async {
      final repo = _FakeSettingsRepository();
      final cubit = SettingsCubit(repo);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        ShadApp(
          theme: lightShadTheme,
          darkTheme: darkShadTheme,
          themeMode: ThemeMode.dark,
          home: BlocProvider<SettingsCubit>.value(
            value: cubit,
            child: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account settings'), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Colour'), findsNothing);
      expect(find.text('Department'), findsNothing);

      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();

      expect(repo.updatedName, 'Dr. Sabyasachi C.');
      expect(repo.updatedEmail, 'sabyasachi@mriu.edu.in');
    });
  });
}
