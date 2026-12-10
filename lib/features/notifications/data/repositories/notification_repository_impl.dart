import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/features/notifications/data/datasources/notification_local_datasource.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final DioClient _dioClient;
  final NotificationLocalDataSource _localDataSource;

  NotificationRepositoryImpl(this._dioClient, this._localDataSource);

  @override
  Future<List<NotificationEntity>> getNotifications() async {
    final response = await _dioClient.get(
      '/notifications',
      queryParameters: const {'group_chat': true},
    );
    final Map<String, dynamic> responseData =
        response.data as Map<String, dynamic>? ?? const {};
    final data = responseData['data'] as Map<String, dynamic>? ?? const {};
    final List<dynamic> notifications =
        data['notifications'] as List<dynamic>? ?? const [];

    final notificationList = notifications
        .whereType<Map<String, dynamic>>()
        .map(_parseNotification)
        .toList(growable: false);

    await cacheNotifications(notificationList);
    return notificationList;
  }

  NotificationEntity _parseNotification(Map<String, dynamic> json) {
    final rawTimestamp = json['created_at'] as String?;
    final parsedTimestamp = rawTimestamp == null
        ? null
        : DateTime.tryParse(rawTimestamp);
    final timestampUnknown =
        json['timestamp_unknown'] == true || parsedTimestamp == null;

    final rawMetadata = json['metadata'];
    final rawData = json['data'];
    Map<String, dynamic>? metadata;
    if (rawMetadata is Map<String, dynamic>) {
      metadata = rawMetadata;
    } else if (rawData is Map<String, dynamic>) {
      metadata = rawData;
    }

    final groupedIds = (json['grouped_ids'] as List<dynamic>? ?? const [])
        .map((id) => id.toString())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    return NotificationEntity(
      id: json['id'].toString(),
      title: (json['title'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      type: (json['type'] as String?) ?? '',
      isRead: json['read'] == true,
      createdAt:
          parsedTimestamp ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      metadata: metadata,
      deepLink: json['deep_link'] as String?,
      groupedIds: groupedIds,
      timestampUnknown: timestampUnknown,
    );
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    await _dioClient.put('/notifications/$notificationId/read');
  }

  @override
  Future<void> markAllAsRead() async {
    await _dioClient.put('/notifications/read-all');
  }

  @override
  Future<int> getUnreadCount() async {
    try {
      final response = await _dioClient.get('/notifications/unread-count');
      return (response.data['data']['unread_count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      final cached = await getCachedNotifications();
      return cached.where((n) => !n.isRead).length;
    }
  }

  @override
  Future<void> cacheNotifications(
    List<NotificationEntity> notifications,
  ) async {
    await _localDataSource.cacheNotifications(notifications);
  }

  @override
  Future<List<NotificationEntity>> getCachedNotifications() async {
    return await _localDataSource.getCachedNotifications();
  }
}
