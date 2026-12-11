import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/core/network/session_store.dart';
import 'package:mride/features/splash/bloc/splash_bloc.dart';
import 'package:mride/features/splash/bloc/splash_event.dart';
import 'package:mride/features/splash/bloc/splash_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => respond(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody reply(int status, Map<String, dynamic> data) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<DioClient> setup(_Adapter adapter) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final dio = Dio(BaseOptions(baseUrl: DioClient.baseUrl))
      ..httpClientAdapter = adapter;
    final client = DioClient.test();
    await client.init(transport: dio);
    addTearDown(client.dispose);
    await client.saveTokens('original-access', 'original-refresh');
    return client;
  }

  test('concurrent and late expired requests share one rotation', () async {
    var refreshes = 0;
    var originals = 0;
    var replays = 0;
    final concurrent = Completer<void>();
    final lateRequest = Completer<void>();
    final releaseLateExpiry = Completer<void>();

    final client = await setup(
      _Adapter((request) async {
        if (request.path == '/auth/refresh') {
          refreshes++;
          expect(request.headers['Authorization'], isNull);
          expect(request.headers['X-Refresh-Rotation'], '1');
          expect(request.data, {'refresh_token': 'original-refresh'});
          await concurrent.future;
          return reply(200, {
            'data': {
              'token': 'rotated-access',
              'refresh_token': 'rotated-refresh',
            },
          });
        }
        if (request.headers['Authorization'] == 'Bearer original-access') {
          if (++originals == 2) concurrent.complete();
          if (request.path == '/late') {
            lateRequest.complete();
            await releaseLateExpiry.future;
          }
          return reply(401, {
            'error': {'code': 'token_expired'},
          });
        }
        expect(request.headers['Authorization'], 'Bearer rotated-access');
        replays++;
        return reply(200, {});
      }),
    );

    final early = Future.wait([client.get('/one'), client.get('/two')]);
    final late = client.get('/late');
    await lateRequest.future;
    await early;
    releaseLateExpiry.complete();
    await late;

    expect(refreshes, 1);
    expect(replays, 3);
    expect(await client.getToken(), 'rotated-access');
    expect(await client.getRefreshToken(), 'rotated-refresh');
  });

  test('a replayed token_expired signs out without another replay', () async {
    var refreshes = 0;
    var attempts = 0;
    final client = await setup(
      _Adapter((request) {
        if (request.path == '/auth/refresh') {
          refreshes++;
          return reply(200, {
            'data': {'token': 'rotated', 'refresh_token': 'next'},
          });
        }
        attempts++;
        return reply(401, {'code': 'token_expired'});
      }),
    );
    final signedOut = client.authStateStream.first;
    await expectLater(client.get('/private'), throwsA(isA<ApiException>()));
    expect(await signedOut, isFalse);
    expect(refreshes, 1);
    expect(attempts, 2);
    expect(await client.getToken(), isNull);
    expect(await client.getRefreshToken(), isNull);
  });

  test('token_invalid signs out without attempting refresh', () async {
    final client = await setup(
      _Adapter((request) {
        expect(request.path, '/private');
        return reply(401, {'code': 'token_invalid'});
      }),
    );
    final signedOut = client.authStateStream.first;
    await expectLater(client.get('/private'), throwsA(isA<ApiException>()));
    expect(await signedOut, isFalse);
    expect(await client.getToken(), isNull);
  });

  test('failed rotation clears both tokens', () async {
    final client = await setup(
      _Adapter((request) {
        if (request.path == '/auth/refresh') return reply(401, {});
        return reply(401, {'code': 'token_expired'});
      }),
    );
    await expectLater(client.get('/private'), throwsA(isA<ApiException>()));
    expect(await client.getToken(), isNull);
    expect(await client.getRefreshToken(), isNull);
  });

  test(
    'signup and signin opt in without attaching session credentials',
    () async {
      final client = await setup(
        _Adapter((request) {
          expect(request.headers['Authorization'], isNull);
          expect(request.headers['X-Refresh-Rotation'], '1');
          return reply(401, {'error': 'Invalid credentials'});
        }),
      );
      for (final path in ['/auth/signup', '/auth/signin']) {
        await expectLater(client.post(path), throwsA(isA<ApiException>()));
      }
      expect(await client.getToken(), 'original-access');
    },
  );

  test('startup migrates legacy tokens and restores through GET /me', () async {
    SharedPreferences.setMockInitialValues({
      'jwt_token': 'legacy-access',
      'refresh_token': 'legacy-refresh',
    });
    FlutterSecureStorage.setMockInitialValues({});
    final transport = Dio(BaseOptions(baseUrl: DioClient.baseUrl))
      ..httpClientAdapter = _Adapter((request) {
        expect(request.path, '/me');
        expect(request.headers['Authorization'], 'Bearer legacy-access');
        return reply(200, {
          'data': {'email_verified': true, 'avatar_url': null},
        });
      });
    final client = DioClient.test();
    await client.init(transport: transport);
    addTearDown(client.dispose);
    final bloc = SplashBloc(client: client);
    addTearDown(bloc.close);
    final restored = bloc.stream.firstWhere(
      (state) => state is SplashAuthenticated,
    );
    bloc.add(AppStarted());
    await restored;

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('jwt_token'), isFalse);
    expect(prefs.containsKey('refresh_token'), isFalse);
    expect(prefs.containsKey(SessionStore.key), isFalse);
    expect(await SessionStore(prefs).read(), (
      accessToken: 'legacy-access',
      refreshToken: 'legacy-refresh',
    ));
  });

  test('startup keeps credentials during a temporary /me failure', () async {
    final client = await setup(
      _Adapter((request) {
        expect(request.path, '/me');
        return reply(503, {});
      }),
    );
    expect(await client.restoreSession(), SessionRestore.unavailable);
    expect(await client.getToken(), 'original-access');
    expect(await client.getRefreshToken(), 'original-refresh');
  });

  test(
    'startup clears stale sessions when /me rejects the credentials',
    () async {
      final client = await setup(
        _Adapter((request) {
          expect(request.path, '/me');
          return reply(401, {'code': 'token_invalid'});
        }),
      );
      expect(await client.restoreSession(), SessionRestore.signInRequired);
      expect(
        await SessionStore(await SharedPreferences.getInstance()).read(),
        isNull,
      );
    },
  );

  test(
    'decodes structured errors, including codes and retry guidance',
    () async {
      final client = await setup(
        _Adapter(
          (_) => ResponseBody.fromString(
            jsonEncode({
              'error': {
                'code': 'rate_limited',
                'message': 'Try again shortly.',
              },
            }),
            429,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
              'retry-after': ['12'],
            },
          ),
        ),
      );
      await expectLater(
        client.post('/auth/signin'),
        throwsA(
          isA<ApiException>()
              .having((error) => error.code, 'code', 'rate_limited')
              .having((error) => error.message, 'message', 'Try again shortly.')
              .having(
                (error) => error.retryAfterSeconds,
                'retryAfterSeconds',
                12,
              ),
        ),
      );
    },
  );

  test(
    'legacy and structured validation internals do not become display text',
    () async {
      const legacy = "Key: 'SignUpRequest.Phone' Error:Field validation failed";
      final client = await setup(
        _Adapter(
          (request) => reply(400, {
            'error': request.path == '/auth/signup'
                ? legacy
                : {
                    'code': 'validation_error',
                    'message': 'SignInRequest.Email is invalid',
                  },
          }),
        ),
      );
      for (final path in ['/auth/signup', '/auth/signin']) {
        await expectLater(
          client.post(path),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'status', 400)
                .having(
                  (error) => error.message,
                  'message',
                  'Check the information you entered and try again.',
                ),
          ),
        );
      }
    },
  );
}
