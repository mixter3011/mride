import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';

import '../../../../core/services/websocket.dart';

part 'notifications_state.dart';

class NotificationsCubit extends Cubit<NotificationsState> {
  final NotificationRepository _repository;
  final WebSocketService _webSocketService = WebSocketService();

  NotificationsCubit(this._repository) : super(NotificationsInitial()) {
    _listenToWebSocket();
  }

  void _listenToWebSocket() {
    _webSocketService.messageStream?.listen((message) {
      if (message['type'] == 'notification') {
        loadNotifications();
      }
    });
  }

  Future<void> loadNotifications() async {
    emit(NotificationsLoading());
    try {
      final notifications = await _repository.getNotifications();
      final unreadCount = await _repository.getUnreadCount();
      emit(
        NotificationsLoaded(
          notifications: notifications,
          unreadCount: unreadCount,
        ),
      );
    } catch (e) {
      emit(NotificationsError(e.toString()));
    }
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _repository.markAsRead(notificationId);

      if (state is NotificationsLoaded) {
        final currentState = state as NotificationsLoaded;
        final updatedNotifications = currentState.notifications.map((n) {
          if (n.id == notificationId) {
            return NotificationEntity(
              id: n.id,
              title: n.title,
              message: n.message,
              type: n.type,
              isRead: true,
              createdAt: n.createdAt,
              metadata: n.metadata,
            );
          }
          return n;
        }).toList();

        final unreadCount = await _repository.getUnreadCount();
        emit(
          NotificationsLoaded(
            notifications: updatedNotifications,
            unreadCount: unreadCount,
          ),
        );
      }
    } catch (e) {
      emit(NotificationsError(e.toString()));
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _repository.markAllAsRead();

      if (state is NotificationsLoaded) {
        final currentState = state as NotificationsLoaded;
        final updatedNotifications = currentState.notifications.map((n) {
          return NotificationEntity(
            id: n.id,
            title: n.title,
            message: n.message,
            type: n.type,
            isRead: true,
            createdAt: n.createdAt,
            metadata: n.metadata,
          );
        }).toList();

        emit(
          NotificationsLoaded(
            notifications: updatedNotifications,
            unreadCount: 0,
          ),
        );
      }
    } catch (e) {
      emit(NotificationsError(e.toString()));
    }
  }

  Future<int> getUnreadCount() async {
    try {
      return await _repository.getUnreadCount();
    } catch (e) {
      return 0;
    }
  }

  Future<void> refreshUnreadCount() async {
    if (state is NotificationsLoaded) {
      final currentState = state as NotificationsLoaded;
      try {
        final unreadCount = await _repository.getUnreadCount();
        emit(
          NotificationsLoaded(
            notifications: currentState.notifications,
            unreadCount: unreadCount,
          ),
        );
      } catch (e) {}
    }
  }
}
