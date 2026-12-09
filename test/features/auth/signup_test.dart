import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:mride/features/auth/presentation/signup_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  testWidgets('signup requires consent and validates documented fields', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ShadApp(
        theme: lightShadTheme,
        darkTheme: darkShadTheme,
        themeMode: ThemeMode.dark,
        home: BlocProvider(
          create: (_) => AuthBloc(),
          child: const SignUpScreen(),
        ),
      ),
    );
    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text('At least 8 characters'), findsOneWidget);
    final submit = find.widgetWithText(FilledButton, 'Create account');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    final checkbox = find.byType(CheckboxListTile);
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid mobile number.'), findsOneWidget);
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
  });
}
