import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/websocket.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/subscription.dart';

abstract class ChatState {}

class ChatInitial extends ChatState {}

class ChatLoading extends ChatState {}

class ChatLoaded extends ChatState {
  final List<ChatMessage> messages;
  final int rideId;

  ChatLoaded({required this.messages, required this.rideId});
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
  final WebSocketService _webSocketService;
  final SubscriptionService _subscriptionService;
  int? _currentRideId;
  List<UnifiedChatRoom>? _activeChatRooms;
  List<UnifiedChatRoom>? _expiredChatRooms;

  ChatCubit(
    this._chatService,
    this._webSocketService,
    this._subscriptionService,
  ) : super(ChatInitial()) {
    _setupWebSocketListener();
  }

  void _setupWebSocketListener() {
    _webSocketService.messageStream!.listen((wsMessage) {
      if (wsMessage['type'] == 'chat_message' && state is ChatLoaded) {
        final currentState = state as ChatLoaded;
        final newMessage = ChatMessage.fromJson(wsMessage['data']);

        if (newMessage.rideId == currentState.rideId) {
          final updatedMessages = [...currentState.messages, newMessage];
          emit(
            ChatLoaded(messages: updatedMessages, rideId: currentState.rideId),
          );
        }
      }

      if (wsMessage['type'] == 'chat_room_update' ||
          wsMessage['type'] == 'subscription_chat_message') {
        if (state is ChatRoomsLoaded || state is ChatRoomsLoading) {
          loadChatRooms();
        } else {
          _updateChatRoomsInBackground();
        }
      }
    });
  }

  Future<void> _updateChatRoomsInBackground() async {
    try {
      final unified = await _loadUnifiedChatRooms();
      _activeChatRooms = unified['active'];
      _expiredChatRooms = unified['expired'];
    } catch (e) {}
  }

  Future<Map<String, List<UnifiedChatRoom>>> _loadUnifiedChatRooms() async {
    final activeRideResponse = await _chatService.getActiveChats();
    final expiredRideResponse = await _chatService.getExpiredChats();

    final subscriptionChats = await _subscriptionService.getSubscriptionChats();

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
    final expiredChats = allChats.where((chat) => chat.isExpired).toList();

    activeChats.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
    expiredChats.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));

    return {'active': activeChats, 'expired': expiredChats};
  }

  Future<void> loadChatRooms() async {
    try {
      emit(ChatRoomsLoading());

      final unified = await _loadUnifiedChatRooms();

      _activeChatRooms = unified['active']!;
      _expiredChatRooms = unified['expired']!;

      emit(
        ChatRoomsLoaded(
          activeChatRooms: _activeChatRooms!,
          expiredChatRooms: _expiredChatRooms!,
        ),
      );
    } catch (e) {
      emit(ChatRoomsError(e.toString()));
    }
  }

  List<UnifiedChatRoom> getActiveChatRoomsSync() {
    return _activeChatRooms ?? [];
  }

  List<UnifiedChatRoom> getExpiredChatRoomsSync() {
    return _expiredChatRooms ?? [];
  }

  Future<void> loadChatHistory(int rideId) async {
    try {
      emit(ChatLoading());
      _currentRideId = rideId;

      final response = await _chatService.getChatHistory(rideId);
      await markChatAsRead(rideId);

      emit(ChatLoaded(messages: response.messages, rideId: rideId));
    } catch (e) {
      emit(ChatError(e.toString()));
    }
  }

  Future<void> loadSubscriptionChatHistory(int subscriptionId) async {
    try {
      emit(ChatLoading());
      _currentRideId = subscriptionId;

      final response = await _subscriptionService.getSubscriptionChatHistory(
        subscriptionId,
      );
      await _subscriptionService.markSubscriptionChatAsRead(subscriptionId);

      emit(ChatLoaded(messages: response.messages, rideId: subscriptionId));
    } catch (e) {
      emit(ChatError(e.toString()));
    }
  }

  Future<void> sendMessage(int rideId, String message) async {
    if (state is! ChatLoaded) return;

    final currentState = state as ChatLoaded;

    try {
      emit(ChatSending(currentState.messages));

      final newMessage = await _chatService.sendMessage(rideId, message);

      final updatedMessages = [...currentState.messages, newMessage];
      emit(ChatLoaded(messages: updatedMessages, rideId: rideId));

      _updateChatRoomsInBackground();
    } catch (e) {
      emit(ChatLoaded(messages: currentState.messages, rideId: rideId));
      emit(ChatError('Failed to send message: $e'));

      Future.delayed(const Duration(seconds: 2), () {
        if (state is ChatError) {
          emit(ChatLoaded(messages: currentState.messages, rideId: rideId));
        }
      });
    }
  }

  Future<void> sendSubscriptionMessage(
    int subscriptionId,
    String message,
  ) async {
    if (state is! ChatLoaded) return;

    final currentState = state as ChatLoaded;

    try {
      emit(ChatSending(currentState.messages));

      final newMessage = await _subscriptionService.sendSubscriptionMessage(
        subscriptionId,
        message,
      );

      final updatedMessages = [...currentState.messages, newMessage];
      emit(ChatLoaded(messages: updatedMessages, rideId: subscriptionId));

      _updateChatRoomsInBackground();
    } catch (e) {
      emit(ChatLoaded(messages: currentState.messages, rideId: subscriptionId));
      emit(ChatError('Failed to send message: $e'));

      Future.delayed(const Duration(seconds: 2), () {
        if (state is ChatError) {
          emit(
            ChatLoaded(messages: currentState.messages, rideId: subscriptionId),
          );
        }
      });
    }
  }

  Future<void> markChatAsRead(int rideId) async {
    try {
      await _chatService.markChatAsRead(rideId);

      if (state is ChatLoaded || state is ChatSending) {
        _updateChatRoomsInBackground();
      } else if (state is ChatRoomsLoaded) {
        loadChatRooms();
      }
    } catch (e) {}
  }

  Future<void> refreshChat() async {
    if (_currentRideId != null) {
      await loadChatHistory(_currentRideId!);
    }
  }

  Future<void> refreshChatRooms() async {
    await loadChatRooms();
  }

  @override
  Future<void> close() {
    _currentRideId = null;
    _activeChatRooms = null;
    _expiredChatRooms = null;
    return super.close();
  }
}
