import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/auth/presentation/bloc/otp_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'OTP uses generic code feedback and observes the server retry wait',
    () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      var verificationAttempts = 0;
      final transport = Dio(BaseOptions(baseUrl: DioClient.baseUrl))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              if (request.path == '/auth/send-email-otp') {
                handler.resolve(
                  Response<void>(requestOptions: request, statusCode: 200),
                );
                return;
              }
              expect(request.path, '/auth/verify-email-otp');
              expect(request.data, {
                'email': 'faculty@mriu.edu.in',
                'code': '012345',
              });
              final status = ++verificationAttempts == 1 ? 400 : 429;
              handler.reject(
                DioException.badResponse(
                  statusCode: status,
                  requestOptions: request,
                  response: Response<void>(
                    requestOptions: request,
                    statusCode: status,
                    headers: Headers.fromMap({
                      'retry-after': ['12'],
                    }),
                  ),
                ),
              );
            },
          ),
        );
      final client = DioClient.test();
      await client.init(transport: transport);
      addTearDown(client.dispose);
      final cubit = OtpCubit('faculty@mriu.edu.in', client: client);
      addTearDown(cubit.close);

      await cubit.sendCode();
      expect(cubit.state.sent, isTrue);
      await cubit.verify('012345');
      expect(
        cubit.state.error,
        'That code did not work. Check the latest email or request a new code.',
      );
      await cubit.verify('012345');
      expect(cubit.state.retrySeconds, 12);
      await cubit.verify('012345');
      expect(verificationAttempts, 2);
    },
  );
}
