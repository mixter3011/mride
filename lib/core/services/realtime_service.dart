import 'dart:async';

import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/services/websocket.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';

enum ChatKind { ride, subscription }

typedef RideChange = ({int rideId, String reason});
typedef RealtimeNotification = ({NotificationEntity? item, int? unreadCount});
typedef RealtimeChat = ({ChatKind kind, int chatId, ChatMessage message});
typedef UnreadSnapshot = ({
  int? notifications,
  ChatKind? kind,
  int? chatId,
  int? chatUnread,
});

/// Decodes the shared socket's frames and signals when REST state needs a resync.
class RealtimeService {
  RealtimeService(WebSocketService socket)
    : this.fromFrames(socket.messageStream!, socket: socket);

  RealtimeService.fromFrames(
    Stream<Map<String, dynamic>> frames, {
    WebSocketService? socket,
  }) : _socket = socket {
    _frames = frames.listen(_decode);
    _reconnections = socket?.reconnections.listen((_) => _resync.add(null));
  }

  final WebSocketService? _socket;
  late final StreamSubscription<Map<String, dynamic>> _frames;
  StreamSubscription<void>? _reconnections;
  final _rides = StreamController<RideChange>.broadcast();
  final _notifications = StreamController<RealtimeNotification>.broadcast();
  final _chats = StreamController<RealtimeChat>.broadcast();
  final _chatRooms = StreamController<void>.broadcast();
  final _counts = StreamController<UnreadSnapshot>.broadcast();
  final _rideRefresh = StreamController<void>.broadcast();
  final _resync = StreamController<void>.broadcast();
  final _recent = <Object>{};
  Timer? _rideDebounce;
  bool _active = false;

  Stream<RideChange> get rideChanged => _rides.stream;
  Stream<RealtimeNotification> get notification => _notifications.stream;
  Stream<RealtimeChat> get chatMessage => _chats.stream;
  Stream<void> get chatRoomsChanged => _chatRooms.stream;
  Stream<UnreadSnapshot> get unreadCounts => _counts.stream;
  Stream<void> get rideRefresh => _rideRefresh.stream;
  Stream<void> get resync => _resync.stream;

  Future<void> start() async {
    _active = true;
    final socket = _socket;
    if (socket == null) return;
    socket.enableReconnection();
    await socket.connect();
  }

  void resume() {
    if (!_active) return;
    _socket?.reconnectIfNeeded();
    _resync.add(null);
  }

  void stop() {
    _active = false;
    _socket?.disconnect();
    _rideDebounce?.cancel();
    _recent.clear();
  }

  bool _remember(Object key) {
    if (!_recent.add(key)) return false;
    if (_recent.length > 512) _recent.remove(_recent.first);
    return true;
  }

  void _decode(Map<String, dynamic> frame) {
    final data = frame['data'];
    if (data is! Map<String, dynamic>) return;
    try {
      switch (frame['type']) {
        case 'ride_changed':
          if (data case {
            'ride_id': final int id,
            'reason': final String reason,
          } when id > 0) {
            _rides.add((rideId: id, reason: reason));
            _rideDebounce?.cancel();
            _rideDebounce = Timer(
              const Duration(milliseconds: 500),
              () => _rideRefresh.add(null),
            );
          }
        case 'notification':
          final row = data['notification'];
          final item = row is Map<String, dynamic> && row['id'] != null
              ? NotificationEntity.fromJson(row)
              : null;
          if (item == null || _remember(('notification', item.id))) {
            _notifications.add((
              item: item,
              unreadCount: _count(data['unread_count']),
            ));
          }
        case 'chat_message':
        case 'subscription_chat_message':
          final kind =
              _chatKind(data['chat_kind']) ??
              (data.containsKey('chat_kind')
                  ? null
                  : frame['type'] == 'subscription_chat_message'
                  ? ChatKind.subscription
                  : ChatKind.ride);
          final id = data['chat_id'] ?? data['ride_id'];
          final messageJson = data['message'];
          if (kind == null || id is! int || id <= 0) return;
          final message = ChatMessage.fromJson(
            messageJson is Map<String, dynamic> ? messageJson : data,
          );
          if (_remember((kind, id, message.id))) {
            _chats.add((kind: kind, chatId: id, message: message));
          }
        case 'chat_room_update':
          _chatRooms.add(null);
        case 'unread_counts':
          final kind = _chatKind(data['chat_kind']);
          final id = data['chat_id'];
          final notifications = _count(data['notifications']);
          final chatUnread = _count(data['chat_unread']);
          if (notifications != null ||
              (kind != null && id is int && id > 0 && chatUnread != null)) {
            _counts.add((
              notifications: notifications,
              kind: kind,
              chatId: id is int ? id : null,
              chatUnread: chatUnread,
            ));
          }
      }
    } on FormatException {
      // A malformed frame must not terminate the shared subscription.
    } on TypeError {
      // A malformed frame must not terminate the shared subscription.
    }
  }

  static ChatKind? _chatKind(Object? value) => switch (value) {
    'ride' => ChatKind.ride,
    'subscription' => ChatKind.subscription,
    _ => null,
  };

  static int? _count(Object? value) =>
      value is int && value >= 0 ? value : null;

  Future<void> close() async {
    stop();
    await _frames.cancel();
    await _reconnections?.cancel();
    await Future.wait([
      _rides.close(),
      _notifications.close(),
      _chats.close(),
      _chatRooms.close(),
      _counts.close(),
      _rideRefresh.close(),
      _resync.close(),
    ]);
  }
}
