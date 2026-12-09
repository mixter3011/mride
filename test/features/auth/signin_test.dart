import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/auth/data/models/auth_request_models.dart';
import 'package:mride/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:mride/features/auth/presentation/signin_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  test('sign-in sends only email and the unchanged password', () {
    final request = SignInRequestModel(
      email: 'faculty@mriu.edu.in',
      password: ' exact password ',
    );
    expect(request.toJson(), {
      'email': 'faculty@mriu.edu.in',
      'password': ' exact password ',
    });
  });

  testWidgets('sign-in asks for faculty email and password', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ShadApp(
        theme: lightShadTheme,
        home: BlocProvider(
          create: (_) => AuthBloc(),
          child: const SigninScreen(),
        ),
      ),
    );

    expect(find.byType(EditableText), findsNWidgets(2));
    expect(find.text('Faculty email'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    await tester.enterText(
      find.byType(EditableText).first,
      'guest@example.org',
    );
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pump();
    expect(
      find.text('Enter your faculty email at mriu.edu.in.'),
      findsOneWidget,
    );
    expect(find.text('Password is required'), findsOneWidget);
  });
}
