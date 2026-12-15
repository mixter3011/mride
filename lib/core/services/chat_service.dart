import 'package:mride/core/network/dio_client.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/injection.dart';

class ChatService {
  ChatService({DioClient? dioClient}) : _dioClient = dioClient;

  DioClient? _dioClient;
  DioClient get _client => _dioClient ??= getIt<DioClient>();

  Future<ChatHistoryResponse> getChatHistory(
    int rideId, {
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final response = await _client.get(
        '/ride/$rideId/chat/history',
        queryParameters: {'limit': limit, 'offset': offset},
      );

      if (response.statusCode == 200) {
        return ChatHistoryResponse.fromJson(response.data['data']);
      } else {
        throw Exception('Failed to fetch chat history');
      }
    } catch (e) {
      throw Exception('Failed to fetch chat history: $e');
    }
  }

  Future<ChatMessage> sendMessage(
    int rideId,
    String message, {
    String? clientMessageId,
  }) async {
    try {
      final response = await _client.post(
        '/ride/$rideId/chat/send',
        data: {
          'message': message,
          if (clientMessageId != null) 'client_msg_id': clientMessageId,
        },
      );

      if (response.statusCode == 200) {
        return ChatMessage.fromJson(response.data['data']);
      } else {
        throw Exception('Failed to send message');
      }
    } catch (e) {
      throw Exception('Failed to send message: $e');
    }
  }

  Future<int> getUnreadCount() async {
    final response = await _client.get<Map<String, dynamic>>(
      '/chat/unread-count',
    );
    final data = response.data!['data'] as Map<String, dynamic>;
    return data['unread_count'] as int;
  }

  Future<List<int>> getRidesWithChats() async {
    try {
      final response = await _client.get('/chat/rides-with-chats');

      if (response.statusCode == 200) {
        final List<dynamic> rideIds = response.data['data']['ride_ids'] ?? [];
        return rideIds.map((id) => id as int).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<ChatRoomsResponse> getActiveChats() async {
    try {
      final response = await _client.get('/chat/active');

      if (response.statusCode == 200) {
        return ChatRoomsResponse.fromJson(response.data['data']);
      }
      return ChatRoomsResponse(chatRooms: [], count: 0);
    } catch (e) {
      throw Exception('Failed to fetch active chats: $e');
    }
  }

  Future<ChatRoomsResponse> getExpiredChats() async {
    try {
      final response = await _client.get('/chat/expired');

      if (response.statusCode == 200) {
        return ChatRoomsResponse.fromJson(response.data['data']);
      }
      return ChatRoomsResponse(chatRooms: [], count: 0);
    } catch (e) {
      throw Exception('Failed to fetch expired chats: $e');
    }
  }

  Future<CanSendMessageResponse> canSendMessage(int rideId) async {
    try {
      final response = await _client.get('/ride/$rideId/chat/can-send');

      if (response.statusCode == 200) {
        return CanSendMessageResponse.fromJson(response.data['data']);
      }
      return CanSendMessageResponse(canSend: false, reason: 'Unknown error');
    } catch (e) {
      return CanSendMessageResponse(
        canSend: false,
        reason: 'Failed to check message status',
      );
    }
  }

  Future<bool> markChatAsRead(int rideId) async {
    try {
      final response = await _client.post('/ride/$rideId/chat/mark-read');
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}

class ChatHistoryResponse {
  final List<ChatMessage> messages;
  final int count;

  ChatHistoryResponse({required this.messages, required this.count});

  factory ChatHistoryResponse.fromJson(Map<String, dynamic> json) {
    return ChatHistoryResponse(
      messages:
          (json['messages'] as List<dynamic>?)
              ?.map((msg) => ChatMessage.fromJson(msg))
              .toList() ??
          [],
      count: json['count'] ?? 0,
    );
  }
}

class ChatMessage {
  final int id;
  final int rideId;
  final int senderId;
  final String message;
  final DateTime createdAt;
  final ChatSender sender;
  final bool isMine;
  final bool isRead;
  final String? clientMessageId;

  ChatMessage({
    required this.id,
    required this.rideId,
    required this.senderId,
    required this.message,
    required this.createdAt,
    required this.sender,
    required this.isMine,
    required this.isRead,
    this.clientMessageId,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'],
      rideId: json['ride_id'],
      senderId: json['sender_id'],
      message: json['message'],
      createdAt: DateTime.parse(json['created_at']).toLocal(),
      sender: ChatSender.fromJson(json['sender']),
      isMine: json['is_mine'] ?? false,
      isRead: json['is_read'] ?? false,
      clientMessageId: json['client_msg_id'] as String?,
    );
  }

  ChatMessage withClientMessageId(String value) => ChatMessage(
    id: id,
    rideId: rideId,
    senderId: senderId,
    message: message,
    createdAt: createdAt,
    sender: sender,
    isMine: isMine,
    isRead: isRead,
    clientMessageId: value,
  );
}

class ChatSender {
  final int id;
  final String fullName;
  final String? avatarUrl;

  ChatSender({required this.id, required this.fullName, this.avatarUrl});

  factory ChatSender.fromJson(Map<String, dynamic> json) {
    return ChatSender(
      id: (json['id'] as num?)?.toInt() ?? 0,
      fullName: (json['full_name'] as String?) ?? '',
      avatarUrl: json['avatar_url'] as String?,
    );
  }
}

class ChatRoomsResponse {
  final List<ChatRoomInfo> chatRooms;
  final int count;

  ChatRoomsResponse({required this.chatRooms, required this.count});

  factory ChatRoomsResponse.fromJson(Map<String, dynamic> json) {
    return ChatRoomsResponse(
      chatRooms:
          (json['chat_rooms'] as List<dynamic>?)
              ?.map((room) => ChatRoomInfo.fromJson(room))
              .toList() ??
          [],
      count: json['count'] ?? 0,
    );
  }
}

class ChatRoomInfo {
  final int rideId;
  final int otherUserId;
  final String otherUserName;
  final String? otherUserAvatarUrl;
  final String lastMessage;
  final DateTime lastMessageTime;
  final bool lastMessageRead;
  final int unreadCount;
  final String rideStatus;
  final String fromLocation;
  final String toLocation;
  final DateTime departureTime;
  final bool isDriver;

  ChatRoomInfo({
    required this.rideId,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserAvatarUrl,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.lastMessageRead,
    required this.unreadCount,
    required this.rideStatus,
    required this.fromLocation,
    required this.toLocation,
    required this.departureTime,
    required this.isDriver,
  });

  factory ChatRoomInfo.fromJson(Map<String, dynamic> json) {
    return ChatRoomInfo(
      rideId: json['ride_id'] is int
          ? json['ride_id']
          : int.parse(json['ride_id'].toString()),
      otherUserId: json['other_user_id'] is int
          ? json['other_user_id']
          : int.parse(json['other_user_id'].toString()),
      otherUserName: json['other_user_name']?.toString() ?? '',
      otherUserAvatarUrl:
          json['other_user_avatar_url'] as String? ??
          json['avatar_url'] as String?,
      lastMessage: json['last_message']?.toString() ?? '',
      lastMessageTime: DateTime.parse(json['last_message_time']).toLocal(),
      lastMessageRead: json['last_message_read'] ?? false,
      unreadCount: json['unread_count'] is int
          ? json['unread_count']
          : int.tryParse(json['unread_count']?.toString() ?? '0') ?? 0,
      rideStatus: json['ride_status']?.toString() ?? '',
      fromLocation: json['from_location']?.toString() ?? '',
      toLocation: json['to_location']?.toString() ?? '',
      departureTime: DateTime.parse(json['departure_time']).toLocal(),
      isDriver: json['is_driver'] == true || json['is_driver'] == 'true',
    );
  }
}

class CanSendMessageResponse {
  final bool canSend;
  final String reason;

  CanSendMessageResponse({required this.canSend, required this.reason});

  factory CanSendMessageResponse.fromJson(Map<String, dynamic> json) {
    return CanSendMessageResponse(
      canSend: json['can_send'] ?? false,
      reason: json['reason'] ?? '',
    );
  }
}

enum ChatType { ride, subscription }

class UnifiedChatRoom {
  final int id;
  final ChatType type;
  final int otherUserId;
  final String otherUserName;
  final String? otherUserAvatarUrl;
  final String lastMessage;
  final DateTime lastMessageTime;
  final bool lastMessageRead;
  final int unreadCount;
  final String fromLocation;
  final String toLocation;
  final String departureTime;
  final bool isDriver;
  final String status;

  final String? title;
  final DateTime? departureDateTime;

  UnifiedChatRoom({
    required this.id,
    required this.type,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserAvatarUrl,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.lastMessageRead,
    required this.unreadCount,
    required this.fromLocation,
    required this.toLocation,
    required this.departureTime,
    required this.isDriver,
    required this.status,
    this.title,
    this.departureDateTime,
  });

  factory UnifiedChatRoom.fromRideChatRoom(ChatRoomInfo chatRoom) {
    return UnifiedChatRoom(
      id: chatRoom.rideId,
      type: ChatType.ride,
      otherUserId: chatRoom.otherUserId,
      otherUserName: chatRoom.otherUserName,
      otherUserAvatarUrl: chatRoom.otherUserAvatarUrl,
      lastMessage: chatRoom.lastMessage,
      lastMessageTime: chatRoom.lastMessageTime,
      lastMessageRead: chatRoom.lastMessageRead,
      unreadCount: chatRoom.unreadCount,
      fromLocation: chatRoom.fromLocation,
      toLocation: chatRoom.toLocation,
      departureTime: chatRoom.departureTime.toString(),
      isDriver: chatRoom.isDriver,
      status: chatRoom.rideStatus,
      departureDateTime: chatRoom.departureTime,
    );
  }

  factory UnifiedChatRoom.fromSubscriptionChatRoom(
    SubscriptionChatRoomInfo chatRoom,
  ) {
    return UnifiedChatRoom(
      id: chatRoom.subscriptionId,
      type: ChatType.subscription,
      otherUserId: chatRoom.otherUserId,
      otherUserName: chatRoom.otherUserName,
      lastMessage: chatRoom.lastMessage,
      lastMessageTime: chatRoom.lastMessageTime,
      lastMessageRead: chatRoom.lastMessageRead,
      unreadCount: chatRoom.unreadCount,
      fromLocation: chatRoom.fromLocation,
      toLocation: chatRoom.toLocation,
      departureTime: chatRoom.departureTime,
      isDriver: chatRoom.isDriver,
      status: chatRoom.status,
      title: chatRoom.title,
    );
  }

  bool get isActive => status == 'active' || status == 'started';
  bool get isExpired =>
      status == 'expired' ||
      status == 'completed' ||
      status == 'inactive' ||
      status == 'paused';
  bool get isSubscription => type == ChatType.subscription;
  bool get isRide => type == ChatType.ride;
}
