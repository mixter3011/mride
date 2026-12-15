import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/services/realtime_service.dart';

Map<String, dynamic> chatFrame(String kind) => {
  'type': 'chat_message',
  'data': {
    'chat_kind': kind,
    'chat_id': 42,
    'message': {
      'id': 17,
      'ride_id': 42,
      'sender_id': 3,
      'message': 'At pickup',
      'created_at': '2026-12-15T04:10:00Z',
      'sender': {'id': 3, 'full_name': 'Test driver', 'avatar_url': null},
    },
  },
};

void main() {
  test(
    'decodes typed streams and deduplicates only stable event IDs',
    () async {
      final frames = StreamController<Map<String, dynamic>>();
      final realtime = RealtimeService.fromFrames(frames.stream);
      final rides = <RideChange>[];
      final chats = <RealtimeChat>[];
      final notifications = <RealtimeNotification>[];
      final counts = <UnreadSnapshot>[];
      realtime.rideChanged.listen(rides.add);
      realtime.chatMessage.listen(chats.add);
      realtime.notification.listen(notifications.add);
      realtime.unreadCounts.listen(counts.add);
      final notice = {
        'type': 'notification',
        'data': {
          'unread_count': 9,
          'notification': {
            'id': 55,
            'title': 'Ride cancelled',
            'type': 'ride_cancelled',
          },
        },
      };
      frames.add({
        'type': 'chat_message',
        'data': {'chat_kind': 'ride', 'chat_id': 42},
      });
      frames.add(chatFrame('ride'));
      frames.add(chatFrame('ride'));
      frames.add(chatFrame('subscription'));
      frames.add(notice);
      frames.add(notice);
      frames.add({
        'type': 'ride_changed',
        'data': {'ride_id': 42, 'reason': 'joined'},
      });
      frames.add({
        'type': 'ride_changed',
        'data': {'ride_id': 42, 'reason': 'joined'},
      });
      frames.add({
        'type': 'unread_counts',
        'data': {'notifications': 8},
      });
      frames.add({
        'type': 'unread_counts',
        'data': {'chat_kind': 'ride', 'chat_id': 42, 'chat_unread': 4},
      });
      await Future<void>.delayed(Duration.zero);

      expect(chats.map((event) => event.kind), [
        ChatKind.ride,
        ChatKind.subscription,
      ]);
      expect(chats.first.message.message, 'At pickup');
      expect(notifications.single.item?.id, '55');
      expect(notifications.single.unreadCount, 9);
      expect(rides.length, 2);
      expect(counts.first.notifications, 8);
      expect(counts.last.chatUnread, 4);

      await realtime.close();
      await frames.close();
    },
  );
}
