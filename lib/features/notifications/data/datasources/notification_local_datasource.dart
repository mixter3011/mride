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
            'created_at': n.createdAt.toUtc().toIso8601String(),
            'metadata': n.metadata,
            'deep_link': n.deepLink,
            'grouped_ids': n.groupedIds,
            'timestamp_unknown': n.timestampUnknown,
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
        .whereType<Map<String, dynamic>>()
        .map(
          (json) => NotificationEntity(
            id: json['id'].toString(),
            title: (json['title'] as String?) ?? '',
            message: (json['message'] as String?) ?? '',
            type: (json['type'] as String?) ?? '',
            isRead: json['is_read'] == true,
            createdAt:
                DateTime.tryParse((json['created_at'] as String?) ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            metadata: json['metadata'] is Map<String, dynamic>
                ? json['metadata'] as Map<String, dynamic>
                : null,
            deepLink: json['deep_link'] as String?,
            groupedIds: (json['grouped_ids'] as List<dynamic>? ?? const [])
                .map((id) => id.toString())
                .toList(growable: false),
            timestampUnknown: json['timestamp_unknown'] == true,
          ),
        )
        .toList();
  }

  Future<int> getCachedUnreadCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_unreadCountKey) ?? 0;
  }
}
