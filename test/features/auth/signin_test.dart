import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  test(
    'both auth payloads omit an absent or blank phone and include a supplied phone',
    () {
      for (final phone in [null, '', '   ', ' +919876543210 ']) {
        final signin = SignInRequestModel(
          email: 'faculty@mriu.edu.in',
          password: 'password',
          phone: phone,
        );
        final signup = SignUpRequestModel(
          fullName: 'Test Faculty',
          email: 'faculty@mriu.edu.in',
          password: 'password',
          confirmPassword: 'password',
          phone: phone,
        );
        for (final payload in [signin.toJson(), signup.toJson()]) {
          if (phone?.trim().isNotEmpty ?? false) {
            expect(payload['phone'], '+919876543210');
          } else {
            expect(payload.containsKey('phone'), isFalse);
          }
        }
      }
    },
  );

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
    await tester.enterText(find.byType(EditableText).first, 'not-an-email');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets(
    'outside-domain sign-in reaches the server and uses its decision',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final requests = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: DioClient.baseUrl))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              requests.add(request);
              handler.reject(
                DioException.badResponse(
                  statusCode: 403,
                  requestOptions: request,
                  response: Response(
                    statusCode: 403,
                    requestOptions: request,
                    data: {
                      'error': {
                        'code': 'email_domain_not_allowed',
                        'message': 'Forbidden',
                      },
                    },
                  ),
                ),
              );
            },
          ),
        );
      await DioClient().init(transport: dio);
      addTearDown(DioClient().dispose);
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
      final fields = find.byType(EditableText);
      await tester.enterText(fields.at(0), 'guest@example.org');
      await tester.enterText(fields.at(1), 'password');
      await tester.ensureVisible(find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(requests.single.path, '/auth/signin');
      expect(requests.single.data, {
        'email': 'guest@example.org',
        'password': 'password',
      });
      expect(
        find.text('Use an eligible MRIIRS faculty email.'),
        findsOneWidget,
      );
    },
  );
}
