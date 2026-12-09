import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/network/dio_client.dart';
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
}
