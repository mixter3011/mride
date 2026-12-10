import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:mride/features/notifications/presentation/notification_screen.dart';
import 'package:mride/shared/navigation/notification_badge_cubit.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _FakeNotificationRepository implements NotificationRepository {
  _FakeNotificationRepository({
    List<NotificationEntity>? notifications,
    this.failLoad = false,
  }) : _notifications = List.of(notifications ?? const []);

  final List<NotificationEntity> _notifications;
  final bool failLoad;
  final List<String> markedReadIds = [];
  bool markedAllRead = false;

  @override
  Future<List<NotificationEntity>> getNotifications() async {
    if (failLoad) throw Exception('socketexception: offline');
    return List.unmodifiable(_notifications);
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    markedReadIds.add(notificationId);
    for (var i = 0; i < _notifications.length; i++) {
      if (_notifications[i].id == notificationId) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> markAllAsRead() async {
    markedAllRead = true;
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
  }

  @override
  Future<int> getUnreadCount() async =>
      _notifications.where((n) => !n.isRead).length;

  @override
  Future<void> cacheNotifications(
    List<NotificationEntity> notifications,
  ) async {}

  @override
  Future<List<NotificationEntity>> getCachedNotifications() async => const [];
}

Widget _wrapNotifications({
  required NotificationsCubit cubit,
  NotificationBadgeCubit? badgeCubit,
  ValueChanged<String>? onDeepLink,
  ThemeMode themeMode = ThemeMode.light,
  Key? screenKey,
}) {
  Widget child = BlocProvider<NotificationsCubit>.value(
    value: cubit,
    child: NotificationsScreen(key: screenKey, onDeepLink: onDeepLink),
  );
  if (badgeCubit != null) {
    child = BlocProvider<NotificationBadgeCubit>.value(
      value: badgeCubit,
      child: child,
    );
  }
  return ShadApp(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    home: child,
  );
}

void main() {
  group('NotificationsScreen', () {
    testWidgets(
      'groups Today/Earlier, marks grouped chat IDs read, and opens deep link',
      (tester) async {
        final now = DateTime.now();
        final repo = _FakeNotificationRepository(
          notifications: [
            NotificationEntity(
              id: '10',
              title: '3 new messages',
              message: 'Dr. Ananya Sharma in Sector 31 → MRIIRS Gate 1',
              type: 'chat_message',
              isRead: false,
              createdAt: now.subtract(const Duration(minutes: 5)),
              deepLink: '/chat/15',
              groupedIds: const ['10', '9', '8'],
            ),
            NotificationEntity(
              id: '7',
              title: 'Ride reminder',
              message: 'MRIIRS Gate 1 → Sector 31 leaves at 05:15 PM.',
              type: 'ride_reminder',
              isRead: true,
              createdAt: now.subtract(const Duration(days: 400)),
              deepLink: '/rides/15',
            ),
            NotificationEntity(
              id: '6',
              title: 'System notice',
              message: 'Timestamp missing from server.',
              type: 'general',
              isRead: true,
              createdAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
              timestampUnknown: true,
            ),
          ],
        );
        final cubit = NotificationsCubit(repo);
        final badgeCubit = NotificationBadgeCubit(repo)..setCount(3);
        addTearDown(cubit.close);
        addTearDown(badgeCubit.close);

        String? navigatedTo;
        await tester.pumpWidget(
          _wrapNotifications(
            cubit: cubit,
            badgeCubit: badgeCubit,
            onDeepLink: (target) => navigatedTo = target,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Earlier'), findsOneWidget);
        expect(find.text('3 new messages'), findsOneWidget);
        expect(find.text('Mark all read'), findsOneWidget);
        expect(find.textContaining('w ago'), findsNothing);

        await tester.tap(find.text('3 new messages'));
        await tester.pumpAndSettle();

        expect(repo.markedReadIds, ['10', '9', '8']);
        expect(navigatedTo, '/chat/15');
        expect(badgeCubit.state, 0);
      },
    );

    testWidgets('marks all notifications read and clears badge', (
      tester,
    ) async {
      final now = DateTime.now();
      final repo = _FakeNotificationRepository(
        notifications: [
          NotificationEntity(
            id: '1',
            title: 'Co-traveller joined',
            message: 'Booked 1 seat on your ride.',
            type: 'passenger_joined',
            isRead: false,
            createdAt: now.subtract(const Duration(minutes: 10)),
          ),
        ],
      );
      final cubit = NotificationsCubit(repo);
      final badgeCubit = NotificationBadgeCubit(repo)..setCount(1);
      addTearDown(cubit.close);
      addTearDown(badgeCubit.close);

      await tester.pumpWidget(
        _wrapNotifications(cubit: cubit, badgeCubit: badgeCubit),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();

      expect(repo.markedAllRead, isTrue);
      expect(badgeCubit.state, 0);
      expect(find.text('Mark all read'), findsNothing);
    });

    testWidgets('renders empty and offline error states in dark mode', (
      tester,
    ) async {
      final emptyCubit = NotificationsCubit(_FakeNotificationRepository());
      addTearDown(emptyCubit.close);

      await tester.pumpWidget(
        _wrapNotifications(
          cubit: emptyCubit,
          themeMode: ThemeMode.dark,
          screenKey: const ValueKey('empty'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text('No notifications yet'), findsOneWidget);

      final errorCubit = NotificationsCubit(
        _FakeNotificationRepository(failLoad: true),
      );
      addTearDown(errorCubit.close);

      await tester.pumpWidget(
        _wrapNotifications(
          cubit: errorCubit,
          themeMode: ThemeMode.dark,
          screenKey: const ValueKey('error'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsOneWidget);
      expect(
        find.text('You are offline. Reconnect to book or message.'),
        findsOneWidget,
      );
    });
  });
}
