import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/auth/presentation/account_recovery_screen.dart';
import 'package:mride/features/auth/presentation/bloc/account_recovery_cubit.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  testWidgets('requests a code and submits it with a confirmed new password', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final client = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests.add(request);
            handler.resolve(
              Response<void>(requestOptions: request, statusCode: 200),
            );
          },
        ),
      );
    addTearDown(client.close);
    await tester.pumpWidget(
      ShadApp(
        theme: lightShadTheme,
        darkTheme: darkShadTheme,
        home: BlocProvider(
          create: (_) => AccountRecoveryCubit(client: client),
          child: const AccountRecoveryScreen(),
        ),
      ),
    );

    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter your faculty email at mriu.edu.in.'),
      findsOneWidget,
    );
    expect(requests, isEmpty);
    expect(find.text('Verification code'), findsNothing);

    await tester.enterText(find.byType(EditableText), 'faculty@mriu.edu.in');
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();
    expect(requests.single.path, '/auth/recovery/request');
    expect(requests.single.data, {'email': 'faculty@mriu.edu.in'});
    expect(find.text('Set new password'), findsOneWidget);

    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), '012345');
    await tester.enterText(fields.at(1), 'new password 1');
    await tester.enterText(fields.at(2), 'wrong');
    await tester.ensureVisible(find.text('Update password'));
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();
    expect(find.text('The passwords do not match.'), findsOneWidget);
    expect(requests, hasLength(1));

    await tester.enterText(fields.at(2), 'new password 1');
    await tester.ensureVisible(find.text('Update password'));
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();
    expect(requests.last.path, '/auth/recovery/confirm');
    expect(requests.last.data, {
      'email': 'faculty@mriu.edu.in',
      'code': '012345',
      'password': 'new password 1',
      'confirm_password': 'new password 1',
    });
    for (final request in requests) {
      expect(request.headers['Authorization'], isNull);
    }
    expect(find.text('Password updated'), findsOneWidget);
  });

  test('honours Retry-After and blocks duplicate requests', () async {
    var requests = 0;
    final client = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests++;
            handler.reject(
              DioException.badResponse(
                statusCode: 429,
                requestOptions: request,
                response: Response<void>(
                  requestOptions: request,
                  statusCode: 429,
                  headers: Headers.fromMap({
                    'retry-after': ['12'],
                  }),
                ),
              ),
            );
          },
        ),
      );
    addTearDown(client.close);
    final cubit = AccountRecoveryCubit(client: client);
    addTearDown(cubit.close);

    await cubit.requestCode('faculty@mriu.edu.in');
    expect(cubit.state.secondsRemaining, 12);
    expect(cubit.state.step, RecoveryStep.email);
    await cubit.requestCode('faculty@mriu.edu.in');
    expect(requests, 1);
  });
}
