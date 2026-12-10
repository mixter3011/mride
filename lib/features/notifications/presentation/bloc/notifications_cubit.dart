import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/websocket.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';

part 'notifications_state.dart';

class NotificationsCubit extends Cubit<NotificationsState> {
  final NotificationRepository _repository;
  final WebSocketService? _webSocketService;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  NotificationsCubit(this._repository, {WebSocketService? webSocketService})
    : _webSocketService = webSocketService,
      super(NotificationsInitial()) {
    _listenToWebSocket();
  }

  void _listenToWebSocket() {
    _wsSub = _webSocketService?.messageStream?.listen((message) {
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
      if (!isClosed) {
        emit(
          NotificationsLoaded(
            notifications: notifications,
            unreadCount: unreadCount,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) {
        emit(NotificationsError(_friendlyError(e)));
      }
    }
  }

  Future<void> markNotificationRead(NotificationEntity notification) async {
    if (notification.isRead) return;

    try {
      for (final id in notification.readTargetIds) {
        await _repository.markAsRead(id);
      }

      final current = state;
      if (current is NotificationsLoaded && !isClosed) {
        final targetIds = notification.readTargetIds.toSet();
        final updated = current.notifications
            .map(
              (n) => (n.id == notification.id || targetIds.contains(n.id))
                  ? n.copyWith(isRead: true)
                  : n,
            )
            .toList(growable: false);
        final unreadCount = await _repository.getUnreadCount();
        if (!isClosed) {
          emit(
            NotificationsLoaded(
              notifications: updated,
              unreadCount: unreadCount,
            ),
          );
        }
      }
    } catch (e) {
      if (!isClosed) {
        emit(NotificationsError(_friendlyError(e)));
      }
    }
  }

  Future<void> markAsRead(String notificationId) async {
    final current = state;
    if (current is NotificationsLoaded) {
      final match = current.notifications.where((n) => n.id == notificationId);
      if (match.isNotEmpty) {
        await markNotificationRead(match.first);
        return;
      }
    }
    try {
      await _repository.markAsRead(notificationId);
      await loadNotifications();
    } catch (e) {
      if (!isClosed) {
        emit(NotificationsError(_friendlyError(e)));
      }
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _repository.markAllAsRead();
      final current = state;
      if (current is NotificationsLoaded && !isClosed) {
        final updated = current.notifications
            .map((n) => n.copyWith(isRead: true))
            .toList(growable: false);
        emit(NotificationsLoaded(notifications: updated, unreadCount: 0));
      }
    } catch (e) {
      if (!isClosed) {
        emit(NotificationsError(_friendlyError(e)));
      }
    }
  }

  Future<int> getUnreadCount() async {
    try {
      return await _repository.getUnreadCount();
    } catch (_) {
      return 0;
    }
  }

  Future<void> refreshUnreadCount() async {
    final current = state;
    if (current is NotificationsLoaded) {
      try {
        final unreadCount = await _repository.getUnreadCount();
        if (!isClosed) {
          emit(
            NotificationsLoaded(
              notifications: current.notifications,
              unreadCount: unreadCount,
            ),
          );
        }
      } catch (_) {}
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('network') ||
        text.contains('offline')) {
      return 'You are offline. Reconnect to book or message.';
    }
    return 'Could not load notifications right now. Please try again.';
  }

  @override
  Future<void> close() async {
    await _wsSub?.cancel();
    return super.close();
  }
}
