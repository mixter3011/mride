import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';

class NotificationBadgeCubit extends Cubit<int> {
  NotificationBadgeCubit(this._repository, {RealtimeService? realtime})
    : super(0) {
    if (realtime == null) return;
    _subscriptions.addAll([
      realtime.notification.listen((event) {
        final count = event.unreadCount;
        if (count == null) {
          unawaited(refresh());
        } else {
          setCount(count);
        }
      }),
      realtime.unreadCounts.listen((event) {
        if (event.notifications case final int count) setCount(count);
      }),
      realtime.resync.listen((_) => refresh()),
    ]);
  }

  final NotificationRepository _repository;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  int _revision = 0;

  Future<void> refresh() async {
    final revision = ++_revision;
    try {
      final count = await _repository.getUnreadCount();
      if (!isClosed && revision == _revision) {
        emit(count < 0 ? 0 : count);
      }
    } catch (_) {
      // Keep the last known badge count when a background refresh fails.
    }
  }

  void setCount(int count) {
    ++_revision;
    if (!isClosed) {
      emit(count < 0 ? 0 : count);
    }
  }

  void decrement([int by = 1]) {
    setCount(state - by);
  }

  void clear() => setCount(0);

  @override
  Future<void> close() async {
    await Future.wait(
      _subscriptions.map((subscription) => subscription.cancel()),
    );
    return super.close();
  }
}
