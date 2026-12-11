import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_store.dart';

enum SessionRestore { authenticated, signInRequired, unavailable }

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic data;
  final int? retryAfterSeconds;

  ApiException(
    this.message, {
    this.statusCode,
    this.data,
    this.retryAfterSeconds,
  });

  factory ApiException.fromResponse(Response<dynamic>? response) {
    final data = response?.data;
    final detail = data is Map ? data['error'] : null;
    final candidate = detail is Map
        ? detail['message']
        : detail == null && data is Map
        ? data['message']
        : null;
    // Legacy error strings can include internal validator type and field names.
    final fallback = switch (response?.statusCode) {
      400 || 422 => 'Check the information you entered and try again.',
      413 => 'This request is too large. Check your entries.',
      _ => 'Could not complete the request. Please try again.',
    };
    final message = candidate is String ? candidate.trim() : '';
    return ApiException(
      message.isEmpty || _internalError.hasMatch(message) ? fallback : message,
      statusCode: response?.statusCode,
      data: data,
      retryAfterSeconds: int.tryParse(
        response?.headers.value('retry-after') ?? '',
      ),
    );
  }

  static final _internalError = RegExp(
    r'\b(?:struct|stack trace|panic|validator[.\w]*|field validation)\b|'
    r'\bkey\s*:|\b\w*(?:request|input|payload|params|dto|body)\.\w+',
    caseSensitive: false,
  );

  String? get code => _errorCode(data);

  static String? _errorCode(Object? body) {
    if (body is! Map) return null;
    final error = body['error'];
    final value = error is Map ? error['code'] ?? body['code'] : body['code'];
    return value is String ? value : null;
  }

  @override
  String toString() => 'ApiException: $message (Status: $statusCode)';
}

class NetworkException extends ApiException {
  NetworkException(super.message);
}

class AuthenticationException extends ApiException {
  AuthenticationException(super.message) : super(statusCode: 401);
}

class DioClient {
  static final DioClient _instance = DioClient._internal();
  factory DioClient() => _instance;

  late final Dio _dio;
  late final SessionStore _store;
  SessionTokens? _session;
  bool _sessionLoaded = false;
  static const String baseUrl = 'https://mride.saby.to';

  static const _rotationPaths = {
    '/auth/signup',
    '/auth/signin',
    '/auth/refresh',
  };
  static const _publicPaths = {
    ..._rotationPaths,
    '/auth/recovery/request',
    '/auth/recovery/confirm',
  };
  static const _versionKey = 'auth.sessionVersion';
  static const _retriedKey = 'auth.replayed';

  Future<bool>? _refresh;
  int? _refreshVersion;
  int _sessionVersion = 0;
  Future<void> _sessionWrites = Future.value();

  final StreamController<bool> _authStateController =
      StreamController<bool>.broadcast();
  Stream<bool> get authStateStream => _authStateController.stream;

  DioClient._internal();

  @visibleForTesting
  DioClient.test();

  Future<void> init({Dio? transport}) async {
    _store = SessionStore(await SharedPreferences.getInstance());

    _dio =
        transport ??
        Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 30),
            receiveTimeout: const Duration(seconds: 30),
            sendTimeout: const Duration(seconds: 30),
            contentType: Headers.jsonContentType,
            responseType: ResponseType.json,
            headers: {'Accept': Headers.jsonContentType},
          ),
        );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final path = options.uri.path;
          final sameOrigin = options.uri.origin == Uri.parse(baseUrl).origin;
          if (sameOrigin && _rotationPaths.contains(path)) {
            options.headers['X-Refresh-Rotation'] = '1';
          }

          options.headers.removeWhere(
            (key, _) => key.toLowerCase() == 'authorization',
          );
          if (sameOrigin && !_publicPaths.contains(path)) {
            try {
              await _ensureSessionLoaded();
              await _sessionWrites;
            } catch (error) {
              return handler.reject(
                DioException(requestOptions: options, error: error),
              );
            }
            final version = options.extra.putIfAbsent(
              _versionKey,
              () => _sessionVersion,
            );
            if (version != _sessionVersion) {
              return handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.cancel,
                ),
              );
            }
            final token = getTokenSync();
            if (token != null) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: _handleError,
      ),
    );
  }

  static String? _authErrorCode(Response<dynamic>? response) =>
      ApiException._errorCode(response?.data) ??
      response?.headers.value('x-auth-error-code');

  Future<void> _handleError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    final version = request.extra[_versionKey];
    final sentToken = request.headers['Authorization'];
    if (error.response?.statusCode != 401 ||
        version is! int ||
        version != _sessionVersion ||
        sentToken == null) {
      return handler.next(error);
    }

    try {
      final code = _authErrorCode(error.response);
      final currentToken = getTokenSync();
      final isCurrent = sentToken == 'Bearer $currentToken';
      if (code == 'token_invalid' ||
          (code == 'token_expired' && request.extra[_retriedKey] == true)) {
        if (isCurrent) await _clearSession(expectedVersion: version);
        return handler.next(error);
      }
      if (code != 'token_expired') return handler.next(error);

      // A late 401 can arrive after a concurrent request has already rotated.
      if (isCurrent && !await handleTokenRefresh()) return handler.next(error);
      if (version != _sessionVersion || getTokenSync() == null) {
        return handler.next(error);
      }
      final data = request.data;
      if (data is Stream) return handler.next(error);
      final replay = request.copyWith(
        data: data is FormData ? data.clone() : data,
        extra: {...request.extra, _retriedKey: true},
      );
      return handler.resolve(await _dio.fetch(replay));
    } on DioException catch (failure) {
      return handler.next(failure);
    } catch (failure, stackTrace) {
      return handler.next(
        DioException(
          requestOptions: request,
          error: failure,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<bool> handleTokenRefresh({String? expiredAccessToken}) {
    final current = getTokenSync();
    if (expiredAccessToken != null && current != expiredAccessToken) {
      return Future.value(current != null);
    }
    final version = _sessionVersion;
    if (_refreshVersion == version && _refresh != null) return _refresh!;
    final refresh = _rotateTokens(version);
    _refreshVersion = version;
    _refresh = refresh;
    void finish() {
      if (identical(_refresh, refresh)) {
        _refresh = null;
        _refreshVersion = null;
      }
    }

    unawaited(
      refresh.then<void>((_) => finish(), onError: (Object _) => finish()),
    );
    return refresh;
  }

  Future<bool> _rotateTokens(int version) async {
    try {
      await _sessionWrites;
      final token = await getRefreshToken();
      if (token != null && version == _sessionVersion) {
        final response = await _dio.post<Map<String, dynamic>>(
          '/auth/refresh',
          data: {'refresh_token': token},
        );
        final data = response.data?['data'];
        if (data is Map) {
          final access = data['token'];
          final refresh = data['refresh_token'];
          if (access is String &&
              access.isNotEmpty &&
              refresh is String &&
              refresh.isNotEmpty) {
            return await _persistSession(
              access,
              refresh,
              expectedVersion: version,
            );
          }
        }
      }
    } catch (_) {
      // A rejected, malformed, or unavailable refresh ends this session.
    }

    await _clearSession(expectedVersion: version);
    return false;
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onReceiveProgress: onReceiveProgress,
      );
    } catch (e) {
      throw _handleException(e);
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );
    } catch (e) {
      throw _handleException(e);
    }
  }

  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    try {
      return await _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );
    } catch (e) {
      throw _handleException(e);
    }
  }

  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } catch (e) {
      throw _handleException(e);
    }
  }

  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    try {
      return await _dio.patch<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );
    } catch (e) {
      throw _handleException(e);
    }
  }

  Exception _handleException(dynamic error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return NetworkException('Connection timeout');
        case DioExceptionType.badResponse:
          return ApiException.fromResponse(error.response);
        case DioExceptionType.cancel:
          return ApiException('Request cancelled');
        case DioExceptionType.connectionError:
          return NetworkException('Connection error');
        case DioExceptionType.unknown:
          if (error.error is SocketException) {
            return NetworkException('Network error');
          }
          return ApiException(
            'Could not complete the request. Please try again.',
          );
        default:
          return ApiException(
            'Could not complete the request. Please try again.',
          );
      }
    }
    return ApiException('Could not complete the request. Please try again.');
  }

  Future<void> saveTokens(String accessToken, String refreshToken) async {
    if (accessToken.isEmpty || refreshToken.isEmpty) {
      throw ApiException('Could not save session credentials');
    }
    final version = ++_sessionVersion;
    if (await _persistSession(
          accessToken,
          refreshToken,
          expectedVersion: version,
        ) &&
        version == _sessionVersion) {
      _authStateController.add(true);
    }
  }

  Future<bool> _persistSession(
    String access,
    String refresh, {
    required int expectedVersion,
  }) => _serializeWrite(() async {
    if (_sessionVersion != expectedVersion) return false;
    final tokens = (accessToken: access, refreshToken: refresh);
    await _store.write(tokens);
    _session = tokens;
    _sessionLoaded = true;
    return _sessionVersion == expectedVersion;
  });

  Future<T> _serializeWrite<T>(Future<T> Function() write) {
    final next = _sessionWrites.then((_) => write());
    _sessionWrites = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _ensureSessionLoaded() async {
    if (_sessionLoaded) return;
    await _serializeWrite(() async {
      if (_sessionLoaded) return;
      _session = await _store.read();
      _sessionLoaded = true;
    });
  }

  Future<String?> getToken() async {
    await _ensureSessionLoaded();
    return getTokenSync();
  }

  String? getTokenSync() => _session?.accessToken;

  Future<String?> getRefreshToken() async {
    await _ensureSessionLoaded();
    return _session?.refreshToken;
  }

  Future<SessionRestore> restoreSession() async {
    final version = _sessionVersion;
    try {
      if (await getToken() == null) return SessionRestore.signInRequired;
      final result = await get<Map<String, dynamic>>('/me');
      if (version != _sessionVersion) return SessionRestore.signInRequired;
      final profile = result.data?['data'];
      if (profile is! Map) return SessionRestore.unavailable;
      if (profile['email_verified'] == false) {
        await _clearSession(expectedVersion: version);
        return SessionRestore.signInRequired;
      }
      return SessionRestore.authenticated;
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 404) {
        try {
          await _clearSession(expectedVersion: version);
          return SessionRestore.signInRequired;
        } catch (_) {
          return SessionRestore.unavailable;
        }
      }
      return SessionRestore.unavailable;
    } catch (_) {
      return SessionRestore.unavailable;
    }
  }

  Future<void> clearTokens() => _clearSession();

  Future<void> _clearSession({int? expectedVersion}) async {
    if (expectedVersion != null && _sessionVersion != expectedVersion) return;
    final version = ++_sessionVersion;
    try {
      await _serializeWrite(() async {
        _session = null;
        _sessionLoaded = true;
        await _store.clear();
      });
    } finally {
      if (version == _sessionVersion) _authStateController.add(false);
    }
  }

  Future<bool> isAuthenticated() async =>
      (await getToken())?.isNotEmpty ?? false;

  bool isAuthenticatedSync() => getTokenSync()?.isNotEmpty ?? false;

  Future<bool> checkHealth() async {
    try {
      final response = await get('/health');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Health check failed: $e');
      return false;
    }
  }

  Future<void> forceLogout() => clearTokens();

  void dispose() {
    _authStateController.close();
    _dio.close();
  }

  Dio get dio => _dio;
}
