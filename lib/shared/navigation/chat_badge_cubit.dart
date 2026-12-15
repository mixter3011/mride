import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/core/services/subscription.dart';

class ChatBadgeCubit extends Cubit<int> {
  ChatBadgeCubit(this._chats, this._subscriptions, {RealtimeService? realtime})
    : super(0) {
    if (realtime == null) return;
    _eventSubscriptions.addAll([
      realtime.unreadCounts.listen((count) {
        if (count.chatUnread != null) _scheduleRefresh();
      }),
      realtime.chatMessage.listen((_) => _scheduleRefresh()),
      realtime.chatRoomsChanged.listen((_) => _scheduleRefresh()),
      realtime.resync.listen((_) => refresh()),
    ]);
  }

  final ChatService _chats;
  final SubscriptionService _subscriptions;
  int _rideUnread = 0;
  int _recurringUnread = 0;
  int _refreshId = 0;

  Future<void> refresh() async {
    final request = ++_refreshId;
    final counts = await Future.wait([
      _chats.getUnreadCount().catchError((_) => _rideUnread),
      _subscriptions
          .getSubscriptionChats()
          .then(
            (rooms) => rooms.fold<int>(
              0,
              (count, room) => count + math.max(0, room.unreadCount),
            ),
          )
          .catchError((_) => _recurringUnread),
    ]);
    if (isClosed || request != _refreshId) return;
    _rideUnread = math.max(0, counts[0]);
    _recurringUnread = counts[1];
    emit(_rideUnread + _recurringUnread);
  }

  final _eventSubscriptions = <StreamSubscription<dynamic>>[];
  Timer? _refreshTimer;

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 150), refresh);
  }

  @override
  Future<void> close() async {
    _refreshTimer?.cancel();
    await Future.wait(
      _eventSubscriptions.map((subscription) => subscription.cancel()),
    );
    return super.close();
  }
}
