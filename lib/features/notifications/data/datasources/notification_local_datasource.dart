import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';

class NotificationLocalDataSource {
  static const String _notificationsKey = 'cached_notifications';
  static const String _unreadCountKey = 'unread_notifications_count';

  Future<void> cacheNotifications(
    List<NotificationEntity> notifications,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final notificationsJson = notifications
        .map(
          (n) => {
            'id': n.id,
            'title': n.title,
            'message': n.message,
            'type': n.type,
            'is_read': n.isRead,
            'created_at': n.createdAt.toIso8601String(),
            'metadata': n.metadata,
          },
        )
        .toList();

    await prefs.setString(_notificationsKey, jsonEncode(notificationsJson));

    final unreadCount = notifications.where((n) => !n.isRead).length;
    await prefs.setInt(_unreadCountKey, unreadCount);
  }

  Future<List<NotificationEntity>> getCachedNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_notificationsKey);

    if (cached == null) return [];

    final List<dynamic> data = jsonDecode(cached);
    return data
        .map(
          (json) => NotificationEntity(
            id: json['id'],
            title: json['title'],
            message: json['message'],
            type: json['type'],
            isRead: json['is_read'] ?? false,
            createdAt: DateTime.parse(json['created_at']),
            metadata: json['metadata'],
          ),
        )
        .toList();
  }

  Future<int> getCachedUnreadCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_unreadCountKey) ?? 0;
  }
}
