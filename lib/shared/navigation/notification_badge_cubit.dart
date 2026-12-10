import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';

class NotificationBadgeCubit extends Cubit<int> {
  NotificationBadgeCubit(this._repository) : super(0);

  final NotificationRepository _repository;

  Future<void> refresh() async {
    try {
      final count = await _repository.getUnreadCount();
      if (!isClosed) {
        emit(count < 0 ? 0 : count);
      }
    } catch (_) {
      // Keep the last known badge count when a background refresh fails.
    }
  }

  void setCount(int count) {
    if (!isClosed) {
      emit(count < 0 ? 0 : count);
    }
  }

  void decrement([int by = 1]) {
    if (!isClosed) {
      final next = state - by;
      emit(next < 0 ? 0 : next);
    }
  }

  void clear() {
    if (!isClosed) {
      emit(0);
    }
  }
}
