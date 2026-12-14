import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/services/subscription.dart';

class ChatBadgeCubit extends Cubit<int> {
  ChatBadgeCubit(this._chats, this._subscriptions) : super(0);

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
}
