import 'dart:convert';

import 'package:mride/core/network/dio_client.dart';
import 'package:mride/injection.dart';

import 'chat_service.dart';

class SubscriptionService {
  SubscriptionService({DioClient? dioClient}) : _dioClient = dioClient;

  DioClient? _dioClient;
  DioClient get _client => _dioClient ??= getIt<DioClient>();

  Future<SubscriptionResp> createSubscription({
    required String title,
    required String description,
    required String carNumber,
    required String carModel,
    required int passengerCount,
    required double price,
    required String fromLocation,
    required String toLocation,
    required String departureTime,
    required List<String> recurringDays,
    required DateTime startDate,
    DateTime? endDate,
    required int maxSubscribers,
    required int notificationTime,
  }) async {
    try {
      final response = await _client.post(
        '/subscription/create',
        data: {
          'title': title,
          'description': description,
          'car_number': carNumber,
          'car_model': carModel,
          'passenger_count': passengerCount,
          'price': price,
          'from_location': fromLocation,
          'to_location': toLocation,
          'departure_time': departureTime,
          'recurring_days': recurringDays,
          'start_date': startDate.toUtc().toIso8601String(),
          if (endDate != null) 'end_date': endDate.toUtc().toIso8601String(),
          'max_subscribers': maxSubscribers,
          'notification_time': notificationTime,
        },
      );
      return SubscriptionResp.fromJson(response.data['data']);
    } catch (e) {
      throw Exception('Failed to create subscription: $e');
    }
  }

  Future<SubscriptionResp> getSubscription(int subscriptionId) async {
    try {
      final response = await _client.get('/subscription/$subscriptionId');
      return SubscriptionResp.fromJson(response.data['data']);
    } catch (e) {
      throw Exception('Failed to get subscription: $e');
    }
  }

  Future<bool> updateSubscription(
    int subscriptionId,
    Map<String, dynamic> updates,
  ) async {
    try {
      final response = await _client.put(
        '/subscription/$subscriptionId',
        data: updates,
      );
      return response.statusCode == 200;
    } catch (e) {
      throw Exception('Failed to update subscription: $e');
    }
  }

  Future<bool> deleteSubscription(int subscriptionId) async {
    try {
      final response = await _client.delete('/subscription/$subscriptionId');
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      throw Exception('Failed to delete subscription: $e');
    }
  }

  Future<bool> subscribeToRide(int subscriptionId) async {
    try {
      final response = await _client.post(
        '/subscription/$subscriptionId/subscribe',
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      throw Exception('Failed to subscribe to ride: $e');
    }
  }

  Future<bool> unsubscribeFromRide(int subscriptionId) async {
    try {
      final response = await _client.delete(
        '/subscription/$subscriptionId/unsubscribe',
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      throw Exception('Failed to unsubscribe from ride: $e');
    }
  }

  Future<List<SubscriptionResp>> getMySubscriptions() async {
    try {
      final response = await _client.get('/subscriptions/my');
      final List<dynamic> data = response.data['data'] ?? [];
      return data.map((json) => SubscriptionResp.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to get my subscriptions: $e');
    }
  }

  Future<List<SubscriptionResp>> getMySubscribedRides() async {
    try {
      final response = await _client.get('/subscriptions/subscribed');
      final List<dynamic> data = response.data['data'] ?? [];
      return data.map((json) => SubscriptionResp.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to get subscribed rides: $e');
    }
  }

  Future<List<SubscriptionResp>> searchSubscriptions({
    String? from,
    String? to,
    String? departureTime,
    String? weekDay,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (from != null) queryParams['from'] = from;
      if (to != null) queryParams['to'] = to;
      if (departureTime != null) queryParams['departure_time'] = departureTime;
      if (weekDay != null) queryParams['weekday'] = weekDay;

      final response = await _client.get(
        '/subscriptions/search',
        queryParameters: queryParams,
      );
      final List<dynamic> data = response.data['data'] ?? [];
      return data.map((json) => SubscriptionResp.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to search subscriptions: $e');
    }
  }

  Future<List<SubscriptionResp>> getNearbySubscriptions({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    double radiusKM = 10,
    String? departureTime,
    String? weekDay,
  }) async {
    try {
      final queryParams = {
        'from_lat': fromLatitude,
        'from_lng': fromLongitude,
        'to_lat': toLatitude,
        'to_lng': toLongitude,
        'radius': radiusKM,
        if (departureTime != null) 'departure_time': departureTime,
        if (weekDay != null) 'weekday': weekDay,
      };

      final response = await _client.get(
        '/subscriptions/nearby',
        queryParameters: queryParams,
      );
      final List<dynamic> data = response.data['data'] ?? [];
      return data.map((json) => SubscriptionResp.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to get nearby subscriptions: $e');
    }
  }

  Future<List<SubscriptionResp>> getAllSubscriptions() async {
    try {
      final response = await _client.get('/subscriptions/all');
      final List<dynamic> data = response.data['data'] ?? [];
      return data.map((json) => SubscriptionResp.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to get all subscriptions: $e');
    }
  }

  Future<SubscriptionStats> getSubscriptionStats() async {
    try {
      final response = await _client.get('/subscriptions/stats');
      return SubscriptionStats.fromJson(response.data['data']);
    } catch (e) {
      throw Exception('Failed to get subscription stats: $e');
    }
  }

  Future<bool> toggleNotifications(int subscriptionId, bool enabled) async {
    try {
      final response = await _client.post(
        '/subscription/$subscriptionId/notifications/toggle',
        data: {'enabled': enabled},
      );
      return response.statusCode == 200;
    } catch (e) {
      throw Exception('Failed to toggle notifications: $e');
    }
  }

  Future<ChatHistoryResponse> getSubscriptionChatHistory(
    int subscriptionId, {
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final response = await _client.get(
        '/subscription/$subscriptionId/chat/history',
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

  Future<ChatMessage> sendSubscriptionMessage(
    int subscriptionId,
    String message, {
    String? clientMessageId,
  }) async {
    try {
      final response = await _client.post(
        '/subscription/$subscriptionId/chat/send',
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

  Future<bool> markSubscriptionChatAsRead(int subscriptionId) async {
    try {
      final response = await _client.post(
        '/subscription/$subscriptionId/chat/mark-read',
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<List<SubscriptionChatRoomInfo>> getSubscriptionChats() async {
    try {
      final response = await _client.get('/subscription-chats');

      if (response.statusCode == 200) {
        final List<dynamic> chatRooms =
            response.data['data']['chat_rooms'] ?? [];
        return chatRooms
            .map((room) => SubscriptionChatRoomInfo.fromJson(room))
            .toList();
      }
      return [];
    } catch (e) {
      throw Exception('Failed to fetch subscription chats: $e');
    }
  }
}

class SubscriptionResp {
  final RideSubscription subscription;
  final SubscriptionDriver driver;
  final List<SubscriptionSubscriber> subscribers;
  final int availableSlots;
  final int subscriberCount;
  final List<DateTime> nextRideDates;
  final bool isSubscribed;

  SubscriptionResp({
    required this.subscription,
    required this.driver,
    this.subscribers = const [],
    required this.availableSlots,
    required this.subscriberCount,
    this.nextRideDates = const [],
    this.isSubscribed = false,
  });

  factory SubscriptionResp.fromJson(Map<String, dynamic> json) {
    return SubscriptionResp(
      subscription: RideSubscription.fromJson(json['subscription']),
      driver: SubscriptionDriver.fromJson(json['driver']),
      subscribers:
          (json['subscribers'] as List<dynamic>?)
              ?.map((s) => SubscriptionSubscriber.fromJson(s))
              .toList() ??
          [],
      availableSlots: json['available_slots'] ?? 0,
      subscriberCount: json['subscriber_count'] ?? 0,
      nextRideDates:
          (json['next_ride_dates'] as List<dynamic>?)
              ?.map((d) => DateTime.parse(d))
              .toList() ??
          [],
      isSubscribed: json['is_subscribed'] ?? false,
    );
  }
}

class RideSubscription {
  final int id;
  final int userId;
  final String title;
  final String description;
  final String carNumber;
  final String carModel;
  final int passengerCount;
  final double? price;
  final String fromLocation;
  final String toLocation;
  final double fromLatitude;
  final double fromLongitude;
  final double toLatitude;
  final double toLongitude;
  final String departureTime;
  final List<String> recurringDays;
  final DateTime startDate;
  final DateTime? endDate;
  final String status;
  final int maxSubscribers;
  final int notificationTime;
  final DateTime createdAt;
  final DateTime updatedAt;

  RideSubscription({
    required this.id,
    required this.userId,
    required this.title,
    required this.description,
    required this.carNumber,
    required this.carModel,
    required this.passengerCount,
    this.price,
    required this.fromLocation,
    required this.toLocation,
    required this.fromLatitude,
    required this.fromLongitude,
    required this.toLatitude,
    required this.toLongitude,
    required this.departureTime,
    required this.recurringDays,
    required this.startDate,
    this.endDate,
    required this.status,
    required this.maxSubscribers,
    required this.notificationTime,
    required this.createdAt,
    required this.updatedAt,
  });

  factory RideSubscription.fromJson(Map<String, dynamic> json) {
    List<String> parsedDays = [];
    final recurringDaysRaw = json['recurring_days'];

    if (recurringDaysRaw is List) {
      parsedDays = List<String>.from(recurringDaysRaw);
    } else if (recurringDaysRaw is String) {
      try {
        final decoded = jsonDecode(recurringDaysRaw);
        if (decoded is List) {
          parsedDays = List<String>.from(decoded);
        }
      } catch (e) {
        print('Error parsing recurring_days: $e');
        parsedDays = [];
      }
    }

    return RideSubscription(
      id: json['id'],
      userId: json['user_id'],
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      carNumber: json['car_number'],
      carModel: json['car_model'],
      passengerCount: json['passenger_count'],
      price: json['price'] != null ? (json['price'] as num).toDouble() : null,
      fromLocation: json['from_location'],
      toLocation: json['to_location'],
      fromLatitude: (json['from_latitude'] as num).toDouble(),
      fromLongitude: (json['from_longitude'] as num).toDouble(),
      toLatitude: (json['to_latitude'] as num).toDouble(),
      toLongitude: (json['to_longitude'] as num).toDouble(),
      departureTime: json['departure_time'],
      recurringDays: parsedDays,
      startDate: DateTime.parse(json['start_date']).toLocal(),
      endDate: json['end_date'] != null
          ? DateTime.parse(json['end_date']).toLocal()
          : null,
      status: json['status'],
      maxSubscribers: json['max_subscribers'],
      notificationTime: json['notification_time'],
      createdAt: DateTime.parse(json['created_at']).toLocal(),
      updatedAt: DateTime.parse(json['updated_at']).toLocal(),
    );
  }
}

class SubscriptionDriver {
  final int id;
  final String fullName;
  final String email;
  final String phone;
  final bool phoneVerified;

  SubscriptionDriver({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.phoneVerified,
  });

  factory SubscriptionDriver.fromJson(Map<String, dynamic> json) {
    return SubscriptionDriver(
      id: json['id'],
      fullName: json['full_name'],
      email: json['email'],
      phone: json['phone'] ?? '',
      phoneVerified: json['phone_verified'] ?? false,
    );
  }
}

class SubscriptionSubscriber {
  final int id;
  final String fullName;
  final String email;

  SubscriptionSubscriber({
    required this.id,
    required this.fullName,
    required this.email,
  });

  factory SubscriptionSubscriber.fromJson(Map<String, dynamic> json) {
    return SubscriptionSubscriber(
      id: json['id'],
      fullName: json['full_name'],
      email: json['email'],
    );
  }
}

class SubscriptionStats {
  final int totalSubscriptions;
  final int activeSubscriptions;
  final int totalSubscribers;
  final int todaysRides;

  SubscriptionStats({
    required this.totalSubscriptions,
    required this.activeSubscriptions,
    required this.totalSubscribers,
    required this.todaysRides,
  });

  factory SubscriptionStats.fromJson(Map<String, dynamic> json) {
    return SubscriptionStats(
      totalSubscriptions: json['total_subscriptions'] ?? 0,
      activeSubscriptions: json['active_subscriptions'] ?? 0,
      totalSubscribers: json['total_subscribers'] ?? 0,
      todaysRides: json['todays_rides'] ?? 0,
    );
  }
}

class SubscriptionChatRoomInfo {
  final int subscriptionId;
  final int otherUserId;
  final String otherUserName;
  final String lastMessage;
  final DateTime lastMessageTime;
  final bool lastMessageRead;
  final int unreadCount;
  final String title;
  final String fromLocation;
  final String toLocation;
  final String departureTime;
  final bool isDriver;
  final String status;

  SubscriptionChatRoomInfo({
    required this.subscriptionId,
    required this.otherUserId,
    required this.otherUserName,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.lastMessageRead,
    required this.unreadCount,
    required this.title,
    required this.fromLocation,
    required this.toLocation,
    required this.departureTime,
    required this.isDriver,
    this.status = 'active',
  });

  factory SubscriptionChatRoomInfo.fromJson(Map<String, dynamic> json) {
    return SubscriptionChatRoomInfo(
      subscriptionId: json['subscription_id'] is int
          ? json['subscription_id']
          : int.parse(json['subscription_id'].toString()),
      otherUserId: json['other_user_id'] is int
          ? json['other_user_id']
          : int.parse(json['other_user_id'].toString()),
      otherUserName: json['other_user_name']?.toString() ?? '',
      lastMessage: json['last_message']?.toString() ?? '',
      lastMessageTime: DateTime.parse(json['last_message_time']).toLocal(),
      lastMessageRead: json['last_message_read'] ?? false,
      unreadCount: json['unread_count'] is int
          ? json['unread_count']
          : int.tryParse(json['unread_count']?.toString() ?? '0') ?? 0,
      title: json['title']?.toString() ?? '',
      fromLocation: json['from_location']?.toString() ?? '',
      toLocation: json['to_location']?.toString() ?? '',
      departureTime: json['departure_time']?.toString() ?? '',
      isDriver: json['is_driver'] == true || json['is_driver'] == 'true',
      status: json['status']?.toString() ?? 'active',
    );
  }

  bool get isActive => status == 'active';
  bool get isExpired =>
      status == 'expired' || status == 'inactive' || status == 'paused';
}
