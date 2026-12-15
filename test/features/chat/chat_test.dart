import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';
import 'package:mride/features/chat/presentation/chat_list_screen.dart';
import 'package:mride/features/chat/presentation/chat_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeChatService extends ChatService {
  _FakeChatService({
    this.activeRooms = const [],
    this.expiredRooms = const [],
    this.historyMessages = const [],
    this.canSend = true,
    this.readOnlyReason = '',
    this.failLoad = false,
    this.failSendCount = 0,
    this.sendGate,
  });

  final List<ChatRoomInfo> activeRooms;
  final List<ChatRoomInfo> expiredRooms;
  final List<ChatMessage> historyMessages;
  final bool canSend;
  final String readOnlyReason;
  final bool failLoad;
  int failSendCount;
  final Completer<void>? sendGate;
  final sentClientIds = <String?>[];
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
  Future<ChatMessage> sendMessage(
    int rideId,
    String message, {
    String? clientMessageId,
  }) async {
    sentClientIds.add(clientMessageId);
    await sendGate?.future;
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
      clientMessageId: clientMessageId,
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

ChatMessage _message(int id, String text, DateTime date) => ChatMessage(
  id: id,
  rideId: 15,
  senderId: 2,
  message: text,
  createdAt: date,
  sender: ChatSender(id: 2, fullName: 'Test driver'),
  isMine: false,
  isRead: false,
);

Map<String, dynamic> _chatFrame(int id, String text, DateTime date) => {
  'type': 'chat_message',
  'data': {
    'chat_kind': 'ride',
    'chat_id': 15,
    'message': {
      'id': id,
      'ride_id': 15,
      'sender_id': 2,
      'message': text,
      'created_at': date.toUtc().toIso8601String(),
      'sender': {'id': 2, 'full_name': 'Test driver'},
    },
  },
};

Widget _wrapChat(Widget child, {ThemeMode themeMode = ThemeMode.light}) {
  return ShadApp(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('both chat send endpoints carry and decode client_msg_id', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final requests = <RequestOptions>[];
    final transport = Dio(BaseOptions(baseUrl: DioClient.baseUrl))
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests.add(request);
            final requestBody = request.data as Map<String, dynamic>;
            final message =
                _chatFrame(
                      42,
                      requestBody['message'] as String,
                      DateTime.utc(2026),
                    )['data']
                    as Map<String, dynamic>;
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: {
                  'data': {
                    ...message['message'] as Map<String, dynamic>,
                    'client_msg_id': requestBody['client_msg_id'],
                  },
                },
              ),
            );
          },
        ),
      );
    final client = DioClient.test();
    await client.init(transport: transport);
    addTearDown(client.dispose);
    final sentRide = await ChatService(
      dioClient: client,
    ).sendMessage(15, 'Ride chat', clientMessageId: 'client-ride-1');
    final sentSubscription = await SubscriptionService(dioClient: client)
        .sendSubscriptionMessage(
          15,
          'Recurring chat',
          clientMessageId: 'client-recurring-1',
        );

    expect(requests.map((request) => request.path), [
      '/ride/15/chat/send',
      '/subscription/15/chat/send',
    ]);
    expect(requests.first.data, {
      'message': 'Ride chat',
      'client_msg_id': 'client-ride-1',
    });
    expect(requests.last.data, {
      'message': 'Recurring chat',
      'client_msg_id': 'client-recurring-1',
    });
    expect(sentRide.clientMessageId, 'client-ride-1');
    expect(sentSubscription.clientMessageId, 'client-recurring-1');
  });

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
        expect(chatService.sentClientIds, hasLength(2));
        expect(chatService.sentClientIds.first, isNotNull);
        expect(chatService.sentClientIds.last, chatService.sentClientIds.first);
      },
    );

    testWidgets(
      'grows the composer, shows an optimistic bubble and reconciles the echo',
      (tester) async {
        final gate = Completer<void>();
        final chatService = _FakeChatService(sendGate: gate);
        final cubit = ChatCubit(chatService, null, _FakeSubscriptionService());
        addTearDown(cubit.close);
        await tester.pumpWidget(
          _wrapChat(
            BlocProvider.value(
              value: cubit,
              child: const ChatScreen(chatId: 15),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final composer = find.byType(TextField);
        expect(tester.widget<TextField>(composer).maxLines, 5);
        const draft = 'Good morning\nWaiting at the gate';
        await tester.enterText(composer, draft);
        await tester.tap(find.byTooltip('Send message'));
        await tester.pumpAndSettle();

        expect(find.text(draft), findsOneWidget);
        expect(find.text('Sending...'), findsOneWidget);
        final localId = chatService.sentClientIds.single;
        expect(
          localId,
          (cubit.state as ChatLoaded).pendingMessages.single.localId,
        );

        gate.complete();
        await tester.pumpAndSettle();
        final sent = cubit.state as ChatLoaded;
        expect(sent.pendingMessages, isEmpty);
        expect(sent.messages.single.clientMessageId, localId);
        expect(find.text(draft), findsOneWidget);
        expect(find.text('Sending...'), findsNothing);
        expect(find.textContaining('Sent'), findsOneWidget);
      },
    );

    testWidgets('groups sender bubbles by day and copies text on long press', (
      tester,
    ) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 12);
      final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
      final chatService = _FakeChatService(
        historyMessages: [
          _message(1, 'Yesterday message', yesterday),
          _message(2, 'Today first', today),
          _message(3, 'Today second', today.add(const Duration(minutes: 1))),
        ],
      );
      final cubit = ChatCubit(chatService, null, _FakeSubscriptionService());
      addTearDown(cubit.close);
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        _wrapChat(
          BlocProvider.value(value: cubit, child: const ChatScreen(chatId: 15)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Test driver'), findsNWidgets(2));
      expect(
        tester.getTopLeft(find.text('Yesterday')).dy,
        lessThan(tester.getTopLeft(find.text('Today')).dy),
      );
      await tester.longPress(find.text('Today second'));
      await tester.pumpAndSettle();
      expect(copied, 'Today second');
    });

    testWidgets(
      'holds the reading position until the new messages chip is opened',
      (tester) async {
        final frames = StreamController<Map<String, dynamic>>();
        final realtime = RealtimeService.fromFrames(frames.stream);
        final now = DateTime.now();
        final history = [
          for (var id = 1; id <= 30; id++)
            _message(
              id,
              'Message $id',
              now.subtract(Duration(minutes: 31 - id)),
            ),
        ];
        final chatService = _FakeChatService(historyMessages: history);
        final cubit = ChatCubit(
          chatService,
          realtime,
          _FakeSubscriptionService(),
        );
        addTearDown(() async {
          await cubit.close();
          await realtime.close();
          await frames.close();
        });
        await tester.pumpWidget(
          _wrapChat(
            BlocProvider.value(
              value: cubit,
              child: const ChatScreen(chatId: 15),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final list = find.byKey(const ValueKey('chat_thread'));
        expect(tester.widget<ListView>(list).reverse, isTrue);
        expect(find.text('Message 30').hitTestable(), findsOneWidget);
        await tester.drag(list, const Offset(0, 440));
        await tester.pumpAndSettle();
        final scroll = tester.widget<ListView>(list).controller!;
        final oldOffset = scroll.offset;
        expect(oldOffset, greaterThan(48));

        tester.view.viewInsets = const FakeViewPadding(bottom: 160);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(scroll.offset, closeTo(oldOffset, 0.1));

        frames.add(_chatFrame(31, 'Incoming while reading', now));
        await tester.pump();
        await tester.pumpAndSettle();
        expect(find.text('New messages'), findsOneWidget);
        expect(scroll.offset, closeTo(oldOffset, 0.1));
        expect(find.text('Incoming while reading').hitTestable(), findsNothing);

        await tester.tap(find.text('New messages'));
        await tester.pumpAndSettle();
        expect(scroll.offset, 0);
        expect(find.text('New messages'), findsNothing);
        expect(
          find.text('Incoming while reading').hitTestable(),
          findsOneWidget,
        );

        frames.add(
          _chatFrame(
            32,
            'Incoming at newest',
            now.add(const Duration(seconds: 1)),
          ),
        );
        await tester.pump();
        await tester.pumpAndSettle();
        expect(find.text('Incoming at newest').hitTestable(), findsOneWidget);
        expect(find.text('New messages'), findsNothing);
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
