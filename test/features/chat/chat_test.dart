import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';
import 'package:mride/features/chat/presentation/chat_list_screen.dart';
import 'package:mride/features/chat/presentation/chat_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _FakeChatService extends ChatService {
  _FakeChatService({
    this.activeRooms = const [],
    this.expiredRooms = const [],
    this.historyMessages = const [],
    this.canSend = true,
    this.readOnlyReason = '',
    this.failLoad = false,
    this.failSendCount = 0,
  });

  final List<ChatRoomInfo> activeRooms;
  final List<ChatRoomInfo> expiredRooms;
  final List<ChatMessage> historyMessages;
  final bool canSend;
  final String readOnlyReason;
  final bool failLoad;
  int failSendCount;
  final List<String> sentMessages = [];

  @override
  Future<ChatRoomsResponse> getActiveChats() async {
    if (failLoad) throw Exception('socketexception');
    return ChatRoomsResponse(chatRooms: activeRooms, count: activeRooms.length);
  }

  @override
  Future<ChatRoomsResponse> getExpiredChats() async {
    if (failLoad) throw Exception('socketexception');
    return ChatRoomsResponse(
      chatRooms: expiredRooms,
      count: expiredRooms.length,
    );
  }

  @override
  Future<ChatHistoryResponse> getChatHistory(
    int rideId, {
    int limit = 50,
    int offset = 0,
  }) async {
    if (failLoad) throw Exception('socketexception');
    return ChatHistoryResponse(
      messages: historyMessages,
      count: historyMessages.length,
    );
  }

  @override
  Future<CanSendMessageResponse> canSendMessage(int rideId) async {
    return CanSendMessageResponse(canSend: canSend, reason: readOnlyReason);
  }

  @override
  Future<ChatMessage> sendMessage(int rideId, String message) async {
    if (failSendCount > 0) {
      failSendCount--;
      throw Exception('send failed');
    }
    sentMessages.add(message);
    return ChatMessage(
      id: 100 + sentMessages.length,
      rideId: rideId,
      senderId: 1,
      message: message,
      createdAt: DateTime.now(),
      sender: ChatSender(id: 1, fullName: 'You'),
      isMine: true,
      isRead: false,
    );
  }

  @override
  Future<bool> markChatAsRead(int rideId) async => true;
}

class _FakeSubscriptionService implements SubscriptionService {
  _FakeSubscriptionService({this.subChats = const []});

  final List<SubscriptionChatRoomInfo> subChats;

  @override
  Future<List<SubscriptionChatRoomInfo>> getSubscriptionChats() async =>
      subChats;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapChat(Widget child, {ThemeMode themeMode = ThemeMode.light}) {
  return ShadApp(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    home: child,
  );
}

void main() {
  group('ChatListScreen', () {
    testWidgets('renders active, recurring, and expired chats with context', (
      tester,
    ) async {
      final now = DateTime.now();
      final chatService = _FakeChatService(
        activeRooms: [
          ChatRoomInfo(
            rideId: 15,
            otherUserId: 2,
            otherUserName: 'Dr. Ananya Sharma',
            lastMessage: 'Waiting near Gate 1 security post.',
            lastMessageTime: now.subtract(const Duration(minutes: 2)),
            lastMessageRead: false,
            unreadCount: 2,
            rideStatus: 'started',
            fromLocation: 'Sector 31',
            toLocation: 'MRIIRS Gate 1',
            departureTime: now.add(const Duration(minutes: 10)),
            isDriver: false,
          ),
        ],
        expiredRooms: [
          ChatRoomInfo(
            rideId: 11,
            otherUserId: 3,
            otherUserName: 'Dr. Rajeshwar Verma',
            lastMessage: 'Thanks for the ride!',
            lastMessageTime: now.subtract(const Duration(days: 2)),
            lastMessageRead: true,
            unreadCount: 0,
            rideStatus: 'completed',
            fromLocation: 'Badkhal Metro',
            toLocation: 'MRIIRS',
            departureTime: now.subtract(const Duration(days: 2)),
            isDriver: true,
          ),
        ],
      );
      final subService = _FakeSubscriptionService(
        subChats: [
          SubscriptionChatRoomInfo(
            subscriptionId: 5,
            otherUserId: 4,
            otherUserName: 'Prof. Priya Nair',
            lastMessage: 'See you Monday morning.',
            lastMessageTime: now.subtract(const Duration(minutes: 15)),
            lastMessageRead: true,
            unreadCount: 0,
            status: 'active',
            fromLocation: 'Sector 21',
            toLocation: 'MRIIRS Gate 1',
            departureTime: '08:15 AM',
            isDriver: false,
            title: 'Weekday Morning',
          ),
        ],
      );
      final cubit = ChatCubit(chatService, null, subService);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _wrapChat(
          BlocProvider<ChatCubit>.value(
            value: cubit,
            child: const ChatListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Active (2)'), findsOneWidget);
      expect(find.text('Dr. Ananya Sharma'), findsOneWidget);
      expect(find.text('In progress'), findsOneWidget);
      expect(find.text('Live'), findsNothing);
      expect(find.text('Repeats'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.byIcon(Icons.done_all), findsNothing);

      await tester.tap(find.text('Expired'));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Rajeshwar Verma'), findsOneWidget);
      expect(find.text('Ride ended'), findsOneWidget);
    });

    testWidgets('renders empty and offline error states in dark mode', (
      tester,
    ) async {
      final emptyCubit = ChatCubit(
        _FakeChatService(),
        null,
        _FakeSubscriptionService(),
      );
      addTearDown(emptyCubit.close);

      await tester.pumpWidget(
        _wrapChat(
          BlocProvider<ChatCubit>.value(
            value: emptyCubit,
            child: const ChatListScreen(key: ValueKey('empty')),
          ),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmptyState), findsOneWidget);

      final errorCubit = ChatCubit(
        _FakeChatService(failLoad: true),
        null,
        _FakeSubscriptionService(),
      );
      addTearDown(errorCubit.close);

      await tester.pumpWidget(
        _wrapChat(
          BlocProvider<ChatCubit>.value(
            value: errorCubit,
            child: const ChatListScreen(key: ValueKey('error')),
          ),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsOneWidget);
    });
  });

  group('ChatScreen', () {
    testWidgets(
      'shows sender names, quick replies, and retries failed messages',
      (tester) async {
        final now = DateTime.now();
        final chatService = _FakeChatService(
          failSendCount: 1,
          historyMessages: [
            ChatMessage(
              id: 1,
              rideId: 15,
              senderId: 2,
              message: 'Starting in 5 minutes.',
              createdAt: now.subtract(const Duration(minutes: 3)),
              sender: ChatSender(id: 2, fullName: 'Dr. Ananya Sharma'),
              isMine: false,
              isRead: true,
            ),
          ],
        );
        final cubit = ChatCubit(chatService, null, _FakeSubscriptionService());
        addTearDown(cubit.close);

        await tester.pumpWidget(
          _wrapChat(
            BlocProvider<ChatCubit>.value(
              value: cubit,
              child: const ChatScreen(chatId: 15),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dr. Ananya Sharma'), findsOneWidget);
        expect(find.text('Starting in 5 minutes.'), findsOneWidget);
        expect(find.text('At pickup point'), findsOneWidget);

        await tester.tap(find.text('At pickup point'));
        await tester.pumpAndSettle();

        expect(find.text('Failed to send'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text('Failed to send'), findsNothing);
        expect(chatService.sentMessages, ['At pickup point']);
      },
    );

    testWidgets('shows read-only banner when chat cannot send', (tester) async {
      final chatService = _FakeChatService(
        canSend: false,
        readOnlyReason: 'Ride ended — this chat is read-only.',
      );
      final cubit = ChatCubit(chatService, null, _FakeSubscriptionService());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _wrapChat(
          BlocProvider<ChatCubit>.value(
            value: cubit,
            child: const ChatScreen(chatId: 15),
          ),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ride ended — this chat is read-only.'), findsOneWidget);
      expect(find.text('At pickup point'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });
  });
}
