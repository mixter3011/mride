import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'package:flutter/foundation.dart';
import 'package:mride/core/network/dio_client.dart';

class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;

  WebSocketChannel? _channel;
  StreamController<Map<String, dynamic>>? _messageController;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  StreamSubscription? _streamSubscription;
  bool _isConnected = false;
  bool _shouldReconnect = true;
  int _reconnectAttempts = 0;
  static const int maxReconnectAttempts = 10;
  static const String wsUrl = 'wss://mride.saby.to/ws';
  static const Duration heartbeatInterval = Duration(seconds: 30);
  static const Duration connectionTimeout = Duration(seconds: 10);

  WebSocketService._internal();

  Stream<Map<String, dynamic>>? get messageStream => _messageController?.stream;
  bool get isConnected => _isConnected;

  Future<void> connect({bool isReconnect = false}) async {
    if (_isConnected && !isReconnect) return;

    final token = await DioClient().getToken();
    if (token == null || token.isEmpty) {
      debugPrint('⚠️ No token available');
      return;
    }

    debugPrint('🔄 Connecting to WebSocket...');
    debugPrint('🔗 URL: $wsUrl');
    debugPrint('🔑 Token: ${token.substring(0, 20)}...');

    _messageController ??= StreamController<Map<String, dynamic>>.broadcast();

    try {
      await _validateToken(token);
      await _connectWithToken(token);
    } catch (e) {
      debugPrint('💥 Connection failed: $e');
      _handleConnectionFailure();
    }
  }

  Future<void> _connectWithToken(String token) async {
    final uri = Uri.parse(wsUrl);
    final cleanToken = token.trim();

    await _streamSubscription?.cancel();
    _streamSubscription = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;

    debugPrint('🔧 Attempting connection with protocol method...');

    try {
      _channel = IOWebSocketChannel.connect(
        uri,
        protocols: ['access_token.$cleanToken'],
        connectTimeout: connectionTimeout,
      );

      await _setupStreamListener();
      debugPrint('✅ Connected using protocol method');
    } catch (protocolError) {
      debugPrint('⚠️ Protocol method failed: $protocolError');
      debugPrint('🔧 Trying headers method...');

      await _channel?.sink.close();
      _channel = null;
      await _streamSubscription?.cancel();
      _streamSubscription = null;

      _channel = IOWebSocketChannel.connect(
        uri,
        headers: {
          'Authorization': 'Bearer $cleanToken',
          'Connection': 'Upgrade',
          'Upgrade': 'websocket',
          'Sec-WebSocket-Version': '13',
        },
        connectTimeout: connectionTimeout,
      );

      await _setupStreamListener();
      debugPrint('✅ Connected using headers method');
    }
  }

  Future<void> _setupStreamListener() async {
    if (_channel == null) return;

    final completer = Completer<void>();
    Timer? timeoutTimer;
    bool connectionEstablished = false;

    timeoutTimer = Timer(connectionTimeout, () {
      if (!completer.isCompleted) {
        completer.completeError('Connection timeout');
      }
    });

    _streamSubscription = _channel!.stream.listen(
      (message) {
        debugPrint('📨 Received: $message');
        _handleMessage(message);

        if (!connectionEstablished) {
          connectionEstablished = true;
          _isConnected = true;
          _reconnectAttempts = 0;
          debugPrint('🟢 WebSocket connected successfully');

          _startHeartbeat();

          if (!completer.isCompleted) {
            timeoutTimer?.cancel();
            completer.complete();
          }
        }
      },
      onError: (error) {
        debugPrint('⚠️ WebSocket error: $error');
        if (!completer.isCompleted) {
          timeoutTimer?.cancel();
          completer.completeError(error);
        }
        _handleConnectionFailure();
      },
      onDone: () {
        debugPrint('🔴 WebSocket connection closed');
        if (!completer.isCompleted) {
          timeoutTimer?.cancel();
          completer.completeError('Connection closed during handshake');
        }
        _handleConnectionFailure();
      },
    );

    await completer.future;

    Timer(const Duration(milliseconds: 500), () {
      if (_isConnected) {
        _sendPing();
      }
    });
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (timer) {
      if (_isConnected) {
        _sendPing();
      } else {
        timer.cancel();
      }
    });
  }

  void _sendPing() {
    sendMessage({
      'type': 'ping',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  void _handleConnectionFailure() {
    _isConnected = false;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _streamSubscription?.cancel();
    _streamSubscription = null;

    if (_shouldReconnect) {
      _attemptReconnect();
    }
  }

  Future<void> _validateToken(String token) async {
    try {
      debugPrint('🔍 Validating token...');
      final response = await DioClient().get('/auth/profile');
      debugPrint('✅ Token is valid (status: ${response.statusCode})');
    } catch (e) {
      debugPrint('⚠️ Token validation failed: $e');
      throw Exception('Invalid token: $e');
    }
  }

  void _handleMessage(dynamic message) {
    try {
      final Map<String, dynamic> data = jsonDecode(message);
      debugPrint('📋 Message type: ${data['type']}');

      if (data['type'] == 'pong') {
        debugPrint('🏓 Pong received');
        return;
      }

      if (_messageController != null && !_messageController!.isClosed) {
        _messageController!.add(data);
      }
    } catch (e) {
      debugPrint('⚠️ Failed to parse message: $e');
    }
  }

  void _attemptReconnect() {
    if (_reconnectAttempts >= maxReconnectAttempts || !_shouldReconnect) {
      debugPrint('🛑 Stopping reconnection attempts');
      return;
    }

    _reconnectAttempts++;
    final baseDelay = math.min(
      5 + (_reconnectAttempts * 2),
      30,
    ); // Cap at 30 seconds
    final jitter = (math.Random().nextDouble() * 2) - 1; // -1 to 1
    final delay = Duration(seconds: (baseDelay + jitter).round().clamp(1, 60));

    debugPrint(
      '🔄 Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts/$maxReconnectAttempts)',
    );

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () {
      if (_shouldReconnect) {
        connect(isReconnect: true);
      }
    });
  }

  void sendMessage(Map<String, dynamic> message) {
    if (_isConnected && _channel != null) {
      try {
        final jsonMessage = jsonEncode(message);
        _channel!.sink.add(jsonMessage);
        if (message['type'] != 'ping') {
          debugPrint('📤 Sent: ${message['type']}');
        }
      } catch (e) {
        debugPrint('⚠️ Send failed: $e');
        _handleConnectionFailure();
      }
    } else {
      debugPrint('⚠️ Cannot send - not connected');
      if (_shouldReconnect && !_isConnected) {
        connect();
      }
    }
  }

  void enableReconnection() {
    _shouldReconnect = true;
    debugPrint('🔄 Reconnection enabled');
  }

  void disableReconnection() {
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
    debugPrint('ℹ️ Reconnection disabled');
  }

  void disconnect() {
    debugPrint('🔌 Disconnecting WebSocket');
    _shouldReconnect = false;
    _isConnected = false;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();

    _streamSubscription?.cancel();
    _streamSubscription = null;

    try {
      _channel?.sink.close();
    } catch (e) {
      debugPrint('⚠️ Error closing WebSocket: $e');
    }
    _channel = null;
  }

  void reconnectIfNeeded() {
    if (!_isConnected && _shouldReconnect) {
      debugPrint('📱 App resumed - reconnecting');
      _reconnectAttempts = 0;
      connect();
    }
  }

  void resetReconnectionAttempts() {
    _reconnectAttempts = 0;
    debugPrint('🔄 Reconnection attempts reset');
  }

  void dispose() {
    disconnect();
    _messageController?.close();
    _messageController = null;
    debugPrint('🗑️ WebSocket service disposed');
  }
}
