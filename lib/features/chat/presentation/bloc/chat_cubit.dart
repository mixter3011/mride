import 'dart:async';
import 'dart:math';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/core/services/realtime_service.dart';

enum OutgoingDeliveryStatus { sending, failed }

class PendingChatMessage {
  const PendingChatMessage({
    required this.localId,
    required this.text,
    required this.createdAt,
    required this.status,
    this.errorMessage,
  });

  final String localId;
  final String text;
  final DateTime createdAt;
  final OutgoingDeliveryStatus status;
  final String? errorMessage;

  PendingChatMessage copyWith({
    OutgoingDeliveryStatus? status,
    String? errorMessage,
  }) {
    return PendingChatMessage(
      localId: localId,
      text: text,
      createdAt: createdAt,
      status: status ?? this.status,
      errorMessage: errorMessage,
    );
  }
}

abstract class ChatState {}

class ChatInitial extends ChatState {}

class ChatLoading extends ChatState {}

class ChatLoaded extends ChatState {
  final List<ChatMessage> messages;
  final int rideId;
  final bool canSend;
  final String? readOnlyReason;
  final UnifiedChatRoom? roomInfo;
  final List<PendingChatMessage> pendingMessages;

  ChatLoaded({
    required this.messages,
    required this.rideId,
    this.canSend = true,
    this.readOnlyReason,
    this.roomInfo,
    this.pendingMessages = const [],
  });

  ChatLoaded copyWith({
    List<ChatMessage>? messages,
    int? rideId,
    bool? canSend,
    String? readOnlyReason,
    UnifiedChatRoom? roomInfo,
    List<PendingChatMessage>? pendingMessages,
  }) {
    return ChatLoaded(
      messages: messages ?? this.messages,
      rideId: rideId ?? this.rideId,
      canSend: canSend ?? this.canSend,
      readOnlyReason: readOnlyReason ?? this.readOnlyReason,
      roomInfo: roomInfo ?? this.roomInfo,
      pendingMessages: pendingMessages ?? this.pendingMessages,
    );
  }
}

class ChatError extends ChatState {
  final String message;

  ChatError(this.message);
}

class ChatSending extends ChatState {
  final List<ChatMessage> messages;

  ChatSending(this.messages);
}

class ChatRoomsLoading extends ChatState {}

class ChatRoomsLoaded extends ChatState {
  final List<UnifiedChatRoom> activeChatRooms;
  final List<UnifiedChatRoom> expiredChatRooms;

  ChatRoomsLoaded({
    required this.activeChatRooms,
    required this.expiredChatRooms,
  });
}

class ChatRoomsError extends ChatState {
  final String message;

  ChatRoomsError(this.message);
}

class ChatCubit extends Cubit<ChatState> {
  final ChatService _chatService;
  final SubscriptionService _subscriptionService;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final _incoming = <ChatMessage>[];
  Timer? _roomsDebounce;
  int _roomsRequest = 0;
  int? _currentRideId;
  bool _currentIsSubscription = false;
  final _messageNonce = Random.secure().nextInt(1 << 30).toRadixString(36);
  int _localMessageCounter = 0;
  int _threadRequest = 0;
  List<UnifiedChatRoom>? _activeChatRooms;
  List<UnifiedChatRoom>? _expiredChatRooms;

  ChatCubit(
    this._chatService,
    RealtimeService? realtime,
    this._subscriptionService,
  ) : super(ChatInitial()) {
    if (realtime == null) return;
    _subscriptions.addAll([
      realtime.chatMessage.listen(_receiveMessage),
      realtime.chatRoomsChanged.listen((_) => _scheduleRoomRefresh()),
      realtime.unreadCounts.listen((count) {
        if (count.chatUnread != null) _scheduleRoomRefresh();
      }),
      realtime.resync.listen((_) {
        if (_currentRideId == null) {
          _scheduleRoomRefresh();
        } else {
          unawaited(refreshChat());
        }
      }),
    ]);
  }

  void _receiveMessage(RealtimeChat event) {
    if (_currentRideId == null) {
      _scheduleRoomRefresh();
      return;
    }
    if (event.chatId != _currentRideId ||
        (event.kind == ChatKind.subscription) != _currentIsSubscription) {
      return;
    }
    final current = state;
    if (current is ChatLoaded) {
      if (current.messages.any((message) => message.id == event.message.id)) {
        return;
      }
      emit(current.copyWith(messages: [...current.messages, event.message]));
    } else if (current is ChatLoading) {
      _incoming.add(event.message);
    }
  }

  void _scheduleRoomRefresh() {
    if (_currentRideId != null) return;
    _roomsDebounce?.cancel();
    _roomsDebounce = Timer(const Duration(milliseconds: 150), () {
      unawaited(loadChatRooms(background: true));
    });
  }

  List<ChatMessage> _mergeMessages(List<ChatMessage> loaded) {
    final current = state;
    final byId = {
      if (current is ChatLoaded)
        for (final message in current.messages) message.id: message,
    };
    for (final message in [...loaded, ..._incoming]) {
      final previousId = byId[message.id]?.clientMessageId;
      byId[message.id] = message.clientMessageId == null && previousId != null
          ? message.withClientMessageId(previousId)
          : message;
    }
    _incoming.clear();
    return byId.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> _updateChatRoomsInBackground() async {
    try {
      final unified = await _loadUnifiedChatRooms();
      _activeChatRooms = unified['active'];
      _expiredChatRooms = unified['expired'];
    } catch (_) {}
  }

  Future<Map<String, List<UnifiedChatRoom>>> _loadUnifiedChatRooms() async {
    final activeRideResponse = await _chatService.getActiveChats();
    final expiredRideResponse = await _chatService.getExpiredChats();

    List<SubscriptionChatRoomInfo> subscriptionChats = const [];
    try {
      subscriptionChats = await _subscriptionService.getSubscriptionChats();
    } catch (_) {
      // Keep ride chats available if subscription chats fail independently.
    }

    final List<UnifiedChatRoom> allChats = [
      ...activeRideResponse.chatRooms.map(
        (room) => UnifiedChatRoom.fromRideChatRoom(room),
      ),
      ...expiredRideResponse.chatRooms.map(
        (room) => UnifiedChatRoom.fromRideChatRoom(room),
      ),
      ...subscriptionChats.map(
        (room) => UnifiedChatRoom.fromSubscriptionChatRoom(room),
      ),
    ];

    final activeChats = allChats.where((chat) => chat.isActive).toList();
    final expiredChats = allChats.where((chat) => !chat.isActive).toList();

    activeChats.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
    expiredChats.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));

    return {'active': activeChats, 'expired': expiredChats};
  }

  Future<void> loadChatRooms({bool background = false}) async {
    final request = ++_roomsRequest;
    try {
      if (!background || state is! ChatRoomsLoaded) emit(ChatRoomsLoading());

      final unified = await _loadUnifiedChatRooms();

      if (isClosed || request != _roomsRequest) return;
      _activeChatRooms = unified['active']!;
      _expiredChatRooms = unified['expired']!;

      if (!isClosed) {
        emit(
          ChatRoomsLoaded(
            activeChatRooms: _activeChatRooms!,
            expiredChatRooms: _expiredChatRooms!,
          ),
        );
      }
    } catch (e) {
      if (!isClosed &&
          request == _roomsRequest &&
          (!background || state is! ChatRoomsLoaded)) {
        emit(ChatRoomsError(_friendlyError(e)));
      }
    }
  }

  List<UnifiedChatRoom> getActiveChatRoomsSync() {
    return _activeChatRooms ?? const [];
  }

  List<UnifiedChatRoom> getExpiredChatRoomsSync() {
    return _expiredChatRooms ?? const [];
  }

  UnifiedChatRoom? _findCachedRoom(int id, {required bool isSubscription}) {
    final all = [...?_activeChatRooms, ...?_expiredChatRooms];
    for (final room in all) {
      if (room.id == id && room.isSubscription == isSubscription) {
        return room;
      }
    }
    return null;
  }

  Future<void> loadChatHistory(
    int rideId, {
    UnifiedChatRoom? roomInfo,
    bool background = false,
  }) async {
    final request = ++_threadRequest;
    try {
      if (!background || state is! ChatLoaded) {
        _incoming.clear();
        emit(ChatLoading());
      }
      _currentRideId = rideId;
      _currentIsSubscription = false;

      final response = await _chatService.getChatHistory(rideId);
      final canSendResp = await _chatService.canSendMessage(rideId);
      await markChatAsRead(rideId);

      final resolvedRoom =
          roomInfo ?? _findCachedRoom(rideId, isSubscription: false);

      if (!isClosed && request == _threadRequest) {
        emit(
          ChatLoaded(
            messages: _mergeMessages(response.messages),
            pendingMessages: state is ChatLoaded
                ? (state as ChatLoaded).pendingMessages
                : const [],
            rideId: rideId,
            canSend: canSendResp.canSend,
            readOnlyReason: canSendResp.canSend
                ? null
                : (canSendResp.reason.isNotEmpty
                      ? canSendResp.reason
                      : 'Ride ended — this chat is read-only.'),
            roomInfo: resolvedRoom,
          ),
        );
      }
    } catch (e) {
      if (!isClosed &&
          request == _threadRequest &&
          (!background || state is! ChatLoaded)) {
        emit(ChatError(_friendlyError(e)));
      }
    }
  }

  Future<void> loadSubscriptionChatHistory(
    int subscriptionId, {
    UnifiedChatRoom? roomInfo,
    bool background = false,
  }) async {
    final request = ++_threadRequest;
    try {
      if (!background || state is! ChatLoaded) {
        _incoming.clear();
        emit(ChatLoading());
      }
      _currentRideId = subscriptionId;
      _currentIsSubscription = true;

      final response = await _subscriptionService.getSubscriptionChatHistory(
        subscriptionId,
      );
      await _subscriptionService.markSubscriptionChatAsRead(subscriptionId);

      final resolvedRoom =
          roomInfo ?? _findCachedRoom(subscriptionId, isSubscription: true);

      if (!isClosed && request == _threadRequest) {
        emit(
          ChatLoaded(
            messages: _mergeMessages(response.messages),
            pendingMessages: state is ChatLoaded
                ? (state as ChatLoaded).pendingMessages
                : const [],
            rideId: subscriptionId,
            canSend: true,
            roomInfo: resolvedRoom,
          ),
        );
      }
    } catch (e) {
      if (!isClosed &&
          request == _threadRequest &&
          (!background || state is! ChatLoaded)) {
        emit(ChatError(_friendlyError(e)));
      }
    }
  }

  Future<void> sendMessage(int rideId, String message) async {
    await _sendOutgoing(rideId, message, isSubscription: false);
  }

  Future<void> sendSubscriptionMessage(
    int subscriptionId,
    String message,
  ) async {
    await _sendOutgoing(subscriptionId, message, isSubscription: true);
  }

  Future<void> retryMessage(String localId) async {
    final current = state;
    if (current is! ChatLoaded || !current.canSend) return;
    final failed = current.pendingMessages
        .where(
          (message) =>
              message.localId == localId &&
              message.status == OutgoingDeliveryStatus.failed,
        )
        .firstOrNull;
    if (failed == null) return;

    final sending = failed.copyWith(status: OutgoingDeliveryStatus.sending);
    emit(
      current.copyWith(
        pendingMessages: [
          for (final item in current.pendingMessages)
            if (item.localId == localId) sending else item,
        ],
      ),
    );
    await _deliver(
      current.rideId,
      sending,
      isSubscription: _currentIsSubscription,
    );
  }

  Future<void> _sendOutgoing(
    int chatId,
    String text, {
    required bool isSubscription,
  }) async {
    final current = state;
    if (current is! ChatLoaded ||
        !current.canSend ||
        current.rideId != chatId ||
        _currentIsSubscription != isSubscription) {
      return;
    }

    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final now = DateTime.now();
    final pending = PendingChatMessage(
      localId:
          'chat_${now.microsecondsSinceEpoch}_${_messageNonce}_${++_localMessageCounter}',
      text: trimmed,
      createdAt: now,
      status: OutgoingDeliveryStatus.sending,
    );

    emit(
      current.copyWith(pendingMessages: [...current.pendingMessages, pending]),
    );
    await _deliver(chatId, pending, isSubscription: isSubscription);
  }

  Future<void> _deliver(
    int chatId,
    PendingChatMessage pending, {
    required bool isSubscription,
  }) async {
    try {
      final sent = isSubscription
          ? await _subscriptionService.sendSubscriptionMessage(
              chatId,
              pending.text,
              clientMessageId: pending.localId,
            )
          : await _chatService.sendMessage(
              chatId,
              pending.text,
              clientMessageId: pending.localId,
            );
      // Older servers may omit the echo. The response still belongs to this
      // request. A different echo must never reconcile another pending bubble.
      final echo = sent.clientMessageId;
      if (echo != null && echo != pending.localId) {
        throw const FormatException('Unexpected chat reconciliation ID');
      }

      final latest = _currentThread(chatId, isSubscription);
      if (latest == null) return;
      final remaining = latest.pendingMessages
          .where((message) => message.localId != pending.localId)
          .toList(growable: false);
      final existing = latest.messages.indexWhere(
        (message) => message.id == sent.id,
      );
      final messages = [...latest.messages];
      final confirmed = echo == null
          ? sent.withClientMessageId(pending.localId)
          : sent;
      if (existing < 0) {
        messages.add(confirmed);
      } else {
        messages[existing] = confirmed;
      }
      emit(latest.copyWith(messages: messages, pendingMessages: remaining));
      unawaited(_updateChatRoomsInBackground());
    } catch (error) {
      final latest = _currentThread(chatId, isSubscription);
      if (latest == null) return;
      emit(
        latest.copyWith(
          pendingMessages: [
            for (final message in latest.pendingMessages)
              if (message.localId == pending.localId)
                message.copyWith(
                  status: OutgoingDeliveryStatus.failed,
                  errorMessage: _friendlyError(error),
                )
              else
                message,
          ],
        ),
      );
    }
  }

  ChatLoaded? _currentThread(int chatId, bool isSubscription) {
    final current = state;
    return !isClosed &&
            current is ChatLoaded &&
            current.rideId == chatId &&
            _currentIsSubscription == isSubscription
        ? current
        : null;
  }

  Future<void> markChatAsRead(int rideId) async {
    try {
      await _chatService.markChatAsRead(rideId);
      if (state is ChatLoaded) {
        _updateChatRoomsInBackground();
      } else if (state is ChatRoomsLoaded) {
        loadChatRooms();
      }
    } catch (_) {}
  }

  Future<void> refreshChat() async {
    if (_currentRideId != null) {
      if (_currentIsSubscription) {
        await loadSubscriptionChatHistory(_currentRideId!, background: true);
      } else {
        await loadChatHistory(_currentRideId!, background: true);
      }
    }
  }

  Future<void> refreshChatRooms() async {
    await loadChatRooms();
  }

  String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('network') ||
        text.contains('offline')) {
      return 'You are offline. Reconnect to book or message.';
    }
    return 'Could not load chats right now. Please try again.';
  }

  @override
  Future<void> close() async {
    _roomsDebounce?.cancel();
    await Future.wait(
      _subscriptions.map((subscription) => subscription.cancel()),
    );
    _currentRideId = null;
    _activeChatRooms = null;
    _expiredChatRooms = null;
    return super.close();
  }
}
