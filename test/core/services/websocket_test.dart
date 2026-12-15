import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/core/services/websocket.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _Sink extends Fake implements WebSocketSink {
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
}

class _Socket extends Fake implements WebSocketChannel {
  final _messages = StreamController<dynamic>();

  @override
  Stream<dynamic> get stream => _messages.stream;

  @override
  final WebSocketSink sink = _Sink();

  @override
  Future<void> get ready => Future.value();

  @override
  int? closeCode;

  Future<void> expire() {
    closeCode = 4401;
    return _messages.close();
  }

  void send(Map<String, dynamic> message) => _messages.add(jsonEncode(message));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<DioClient> session(
    void Function(RequestOptions, RequestInterceptorHandler) reply,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final transport = Dio(BaseOptions(baseUrl: DioClient.baseUrl))
      ..interceptors.add(InterceptorsWrapper(onRequest: reply));
    final client = DioClient.test();
    await client.init(transport: transport);
    addTearDown(client.dispose);
    await client.saveTokens('original-access', 'original-refresh');
    return client;
  }

  test(
    '4401 refreshes once and reconnects with the rotated bearer token',
    () async {
      var refreshes = 0;
      final client = await session((request, handler) {
        refreshes++;
        expect(request.path, '/auth/refresh');
        handler.resolve(
          Response(
            requestOptions: request,
            data: {
              'data': {
                'token': 'replaced-access',
                'refresh_token': 'replaced-refresh',
              },
            },
          ),
        );
      });
      final tokens = <String?>[];
      final first = _Socket();
      final second = _Socket();
      final reconnected = Completer<void>();
      final service = WebSocketService.test(client, (uri, headers) {
        expect(uri.queryParameters, {'events': 'v2'});
        tokens.add(headers['Authorization']);
        if (tokens.length == 1) return first;
        reconnected.complete();
        return second;
      });
      addTearDown(service.dispose);
      await Future.wait([service.connect(), service.connect()]);
      expect(service.isConnected, isTrue);

      final message = service.messageStream!.first;
      final resync = service.reconnections.first;
      await first.expire();
      await reconnected.future;
      await resync;
      second.send({'type': 'test', 'value': 42});
      expect(await message, {'type': 'test', 'value': 42});
      expect(tokens, ['Bearer original-access', 'Bearer replaced-access']);
      expect(refreshes, 1);
      expect(await client.getRefreshToken(), 'replaced-refresh');
    },
  );

  test('failed refresh signs out and leaves the socket disconnected', () async {
    final client = await session((request, handler) {
      expect(request.path, '/auth/refresh');
      handler.reject(
        DioException.badResponse(
          requestOptions: request,
          statusCode: 401,
          response: Response(requestOptions: request, statusCode: 401),
        ),
      );
    });
    final first = _Socket();
    var opens = 0;
    final service = WebSocketService.test(client, (uri, headers) {
      opens++;
      return first;
    });
    addTearDown(service.dispose);
    await service.connect();
    final result = client.authStateStream.first;
    await first.expire();
    expect(await result, isFalse);
    await service.connect();
    expect(opens, 1);
    expect(service.isConnected, isFalse);
    expect(await client.getToken(), isNull);
  });

  test('4401 after an HTTP rotation reuses the newer access token', () async {
    var refreshes = 0;
    final client = await session((request, handler) {
      refreshes++;
      handler.resolve(
        Response(
          requestOptions: request,
          data: {
            'data': {
              'token': 'replaced-access',
              'refresh_token': 'replaced-refresh',
            },
          },
        ),
      );
    });
    final first = _Socket();
    final second = _Socket();
    final reconnected = Completer<String?>();
    var opens = 0;
    final service = WebSocketService.test(client, (uri, headers) {
      if (++opens == 1) return first;
      reconnected.complete(headers['Authorization']);
      return second;
    });
    addTearDown(service.dispose);
    await service.connect();
    expect(await client.handleTokenRefresh(), isTrue);
    await first.expire();
    expect(await reconnected.future, 'Bearer replaced-access');
    expect(refreshes, 1);
  });
}
