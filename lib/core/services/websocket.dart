import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef SocketConnector =
    WebSocketChannel Function(Uri uri, Map<String, String> headers);

class WebSocketService {
  static final _instance = WebSocketService._(DioClient(), _openSocket);
  factory WebSocketService() => _instance;

  WebSocketService._(this._client, this._connector);

  @visibleForTesting
  WebSocketService.test(this._client, this._connector);

  final DioClient _client;
  final SocketConnector _connector;
  WebSocketChannel? _channel;
  StreamController<Map<String, dynamic>>? _messageController;
  StreamSubscription<dynamic>? _streamSubscription;
  final _reconnections = StreamController<void>.broadcast();
  bool _hasConnected = false;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  Future<void>? _connecting;
  bool _isConnected = false;
  bool _shouldReconnect = true;
  bool _recovering = false;
  int _generation = 0;
  int _reconnectAttempts = 0;

  static const int maxReconnectAttempts = 10;
  static const int _expiredCloseCode = 4401;
  static const String wsUrl = 'wss://mride.saby.to/ws';
  static const Duration heartbeatInterval = Duration(seconds: 30);
  static const Duration connectionTimeout = Duration(seconds: 10);

  static WebSocketChannel _openSocket(Uri uri, Map<String, String> headers) =>
      IOWebSocketChannel.connect(
        uri,
        headers: headers,
        connectTimeout: connectionTimeout,
      );

  Stream<Map<String, dynamic>>? get messageStream =>
      (_messageController ??= StreamController.broadcast()).stream;

  Stream<void> get reconnections => _reconnections.stream;

  bool get isConnected => _isConnected;

  Future<void> connect() {
    if (!_shouldReconnect || _isConnected || _recovering) return Future.value();
    if (_connecting case final connection?) return connection;

    _reconnectTimer?.cancel();
    final connection = _connect(_generation);
    _connecting = connection;
    unawaited(
      connection.whenComplete(() {
        if (identical(_connecting, connection)) _connecting = null;
      }),
    );
    return connection;
  }

  Future<void> _connect(int generation) async {
    WebSocketChannel? channel;
    try {
      final token = await _client.getToken();
      if (token == null || !_canReconnect(generation)) return;

      final uri = Uri.parse(wsUrl).replace(queryParameters: {'events': 'v2'});
      final opening = _connector(uri, {'Authorization': 'Bearer $token'});
      channel = opening;
      _channel = opening;
      _streamSubscription = opening.stream.listen(
        _handleMessage,
        onError: (Object _) => _onClosed(opening, token, generation),
        onDone: () => _onClosed(opening, token, generation),
      );
      await opening.ready;
      if (!identical(_channel, opening)) return;

      _isConnected = true;
      _reconnectAttempts = 0;
      _startHeartbeat();
      if (_hasConnected) _reconnections.add(null);
      _hasConnected = true;
    } catch (_) {
      if (channel != null && identical(_channel, channel)) {
        _closeCurrentSocket();
        _scheduleReconnect(generation);
      } else if (channel == null) {
        _scheduleReconnect(generation);
      }
    }
  }

  bool _canReconnect(int generation) =>
      _shouldReconnect && generation == _generation;

  void _onClosed(WebSocketChannel channel, String token, int generation) {
    if (!identical(_channel, channel)) return;
    final code = channel.closeCode;
    _closeCurrentSocket();
    if (!_canReconnect(generation)) return;

    if (code == _expiredCloseCode) {
      _recovering = true;
      unawaited(_recoverFromExpiry(token, generation));
    } else {
      _scheduleReconnect(generation);
    }
  }

  Future<void> _recoverFromExpiry(String token, int generation) async {
    var recovered = false;
    try {
      recovered = await _client.handleTokenRefresh(expiredAccessToken: token);
      await _connecting;
    } catch (_) {
      recovered = false;
    }
    if (generation != _generation) return;
    _recovering = false;
    if (!recovered) {
      disableReconnection();
      return;
    }
    if (_canReconnect(generation)) await connect();
  }

  void _closeCurrentSocket() {
    _heartbeatTimer?.cancel();
    _isConnected = false;
    final channel = _channel;
    _channel = null;
    unawaited(_streamSubscription?.cancel());
    _streamSubscription = null;
    if (channel != null) unawaited(_closeSink(channel));
  }

  Future<void> _closeSink(WebSocketChannel channel) async {
    try {
      await channel.sink.close();
    } catch (_) {
      // The peer may have already disconnected.
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) {
      if (!_isConnected) return;
      sendMessage({
        'type': 'ping',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  void _handleMessage(dynamic message) {
    if (message is! String) return;
    try {
      final data = jsonDecode(message);
      if (data is Map<String, dynamic> && data['type'] != 'pong') {
        _messageController?.add(data);
      }
    } on FormatException {
      debugPrint('Ignoring malformed WebSocket message');
    }
  }

  void _scheduleReconnect(int generation) {
    if (!_canReconnect(generation) ||
        _reconnectAttempts >= maxReconnectAttempts) {
      return;
    }
    _reconnectAttempts++;
    final seconds = math.min(5 + _reconnectAttempts * 2, 30);
    final jitter = math.Random().nextInt(3) - 1;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: seconds + jitter), () {
      if (_canReconnect(generation)) unawaited(connect());
    });
  }

  void sendMessage(Map<String, dynamic> message) {
    final channel = _channel;
    if (!_isConnected || channel == null) {
      unawaited(connect());
      return;
    }
    try {
      channel.sink.add(jsonEncode(message));
    } catch (_) {
      _closeCurrentSocket();
      _scheduleReconnect(_generation);
    }
  }

  void enableReconnection() => _shouldReconnect = true;

  void disableReconnection() {
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
  }

  void disconnect() {
    _generation++;
    _hasConnected = false;
    disableReconnection();
    _connecting = null;
    _recovering = false;
    _closeCurrentSocket();
  }

  void reconnectIfNeeded() {
    if (!_isConnected && _shouldReconnect) {
      resetReconnectionAttempts();
      unawaited(connect());
    }
  }

  void resetReconnectionAttempts() => _reconnectAttempts = 0;

  void dispose() {
    disconnect();
    unawaited(_messageController?.close());
    _messageController = null;
  }
}
