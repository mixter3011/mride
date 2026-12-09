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
    try {
      final response = await _dioClient.get('/notifications');
      final Map<String, dynamic> responseData = response.data;
      final List<dynamic> notifications =
          responseData['data']['notifications'] ?? [];

      final notificationList = notifications
          .map(
            (json) => NotificationEntity(
              id: json['id'].toString(),
              title: json['title'],
              message: json['message'],
              type: json['type'],
              isRead: json['read'] ?? false,
              createdAt: DateTime.parse(json['created_at']),
              metadata: json['data'],
            ),
          )
          .toList();

      await cacheNotifications(notificationList);
      return notificationList;
    } catch (e) {
      return await getCachedNotifications();
    }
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
      return response.data['data']['unread_count'] ?? 0;
    } catch (e) {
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
