import '../entities/notification_entity.dart';

abstract class NotificationRepository {
  Future<List<NotificationEntity>> getNotifications();
  Future<void> markAsRead(String notificationId);
  Future<void> markAllAsRead();
  Future<int> getUnreadCount();
  Future<void> cacheNotifications(List<NotificationEntity> notifications);
  Future<List<NotificationEntity>> getCachedNotifications();
}
