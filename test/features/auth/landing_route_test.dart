import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:mride/features/auth/presentation/signin_screen.dart';
import 'package:mride/features/auth/presentation/signup_screen.dart';
import 'package:mride/features/splash/bloc/splash_bloc.dart';
import 'package:mride/features/splash/presentation/splash_screen.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (label, path, screen) in [
    ('Sign in with faculty email', '/sign-in', SigninScreen),
    ('Create faculty account', '/sign-up', SignUpScreen),
  ]) {
    testWidgets('signed-out landing navigates to $path', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final client = DioClient.test();
      await client.init();
      addTearDown(client.dispose);
      final router = AppRouter.createRouter();
      addTearDown(router.dispose);
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => SplashBloc(client: client)),
            BlocProvider(create: (_) => AuthBloc()),
          ],
          child: ShadApp.router(
            routerConfig: router,
            theme: lightShadTheme,
            darkTheme: darkShadTheme,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FacultyLanding), findsOneWidget);
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target, warnIfMissed: true);
      await tester.pumpAndSettle();
      final destination = find.byType(screen);
      expect(destination, findsOneWidget);
      expect(find.byType(FacultyLanding), findsNothing);
      expect(GoRouterState.of(tester.element(destination)).uri.path, path);

      // Confirm the production OTP redirect is in force in this same router.
      router.go('/verify-otp');
      await tester.pumpAndSettle();
      expect(find.byType(SigninScreen), findsOneWidget);
    });
  }
}
