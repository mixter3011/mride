import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/navigation/deep_link_resolver.dart';
import 'package:mride/shared/navigation/notification_badge_cubit.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _FakeNotificationRepository implements NotificationRepository {
  _FakeNotificationRepository({this.unreadCount = 0});

  int unreadCount;
  int unreadCountCalls = 0;

  @override
  Future<int> getUnreadCount() async {
    unreadCountCalls++;
    return unreadCount;
  }

  @override
  Future<List<NotificationEntity>> getNotifications() async => const [];

  @override
  Future<void> markAsRead(String notificationId) async {}

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> cacheNotifications(
    List<NotificationEntity> notifications,
  ) async {}

  @override
  Future<List<NotificationEntity>> getCachedNotifications() async => const [];
}

Widget _buildTestApp({
  required RouterConfig<Object> routerConfig,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ShadApp.router(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    routerConfig: routerConfig,
  );
}

void main() {
  group('AppRouter shell and bottom navigation', () {
    testWidgets('switches across Home, My Rides, Chats, and Profile tabs', (
      tester,
    ) async {
      final repo = _FakeNotificationRepository(unreadCount: 3);
      final badgeCubit = NotificationBadgeCubit(repo);
      addTearDown(badgeCubit.close);

      final router = AppRouter.createRouter(
        initialLocation: AppRouter.home,
        badgeCubit: badgeCubit,
        shellOverrides: {
          AppRouter.home: (_, _) => const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [Text('Home Body'), NotificationBellButton()],
              ),
            ),
          ),
          AppRouter.rides: (_, _) =>
              const Scaffold(body: Center(child: Text('My Rides Body'))),
          AppRouter.chats: (_, _) =>
              const Scaffold(body: Center(child: Text('Chats Body'))),
          AppRouter.profile: (_, _) =>
              const Scaffold(body: Center(child: Text('Profile Body'))),
        },
        topLevelOverrides: {
          AppRouter.notifications: (_, _) =>
              const Scaffold(body: Center(child: Text('Notifications Inbox'))),
        },
      );

      await tester.pumpWidget(_buildTestApp(routerConfig: router));
      await tester.pumpAndSettle();

      expect(find.text('Home Body'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(repo.unreadCountCalls, greaterThanOrEqualTo(1));

      await tester.tap(find.text('My Rides'));
      await tester.pumpAndSettle();
      expect(find.text('My Rides Body'), findsOneWidget);

      await tester.tap(find.text('Chats'));
      await tester.pumpAndSettle();
      expect(find.text('Chats Body'), findsOneWidget);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile Body'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Home Body'), findsOneWidget);

      await tester.tap(find.byType(NotificationBellButton));
      await tester.pumpAndSettle();
      expect(find.text('Notifications Inbox'), findsOneWidget);
    });

    testWidgets('renders shell and notification badge cleanly in dark mode', (
      tester,
    ) async {
      final repo = _FakeNotificationRepository(unreadCount: 120);
      final badgeCubit = NotificationBadgeCubit(repo);
      addTearDown(badgeCubit.close);

      final router = AppRouter.createRouter(
        initialLocation: AppRouter.settings,
        badgeCubit: badgeCubit,
        shellOverrides: {
          AppRouter.settings: (_, _) => const Scaffold(
            body: Center(child: NotificationBellButton(elevated: true)),
          ),
        },
      );

      await tester.pumpWidget(
        _buildTestApp(routerConfig: router, themeMode: ThemeMode.dark),
      );
      await tester.pumpAndSettle();

      expect(find.text('99+'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('My Rides'), findsOneWidget);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Notifications, 120 unread'),
        findsOneWidget,
      );
    });

    testWidgets('opens deep-link ride stub and routes to My Rides', (
      tester,
    ) async {
      final repo = _FakeNotificationRepository();
      final badgeCubit = NotificationBadgeCubit(repo);
      addTearDown(badgeCubit.close);

      final router = AppRouter.createRouter(
        initialLocation: '/rides/42',
        badgeCubit: badgeCubit,
        shellOverrides: {
          AppRouter.rides: (_, _) =>
              const Scaffold(body: Center(child: Text('My Rides Target'))),
        },
      );

      await tester.pumpWidget(_buildTestApp(routerConfig: router));
      await tester.pumpAndSettle();

      expect(find.text('Ride #42'), findsWidgets);
      await tester.tap(find.text('Go to My Rides'));
      await tester.pumpAndSettle();
      expect(find.text('My Rides Target'), findsOneWidget);
    });
  });

  group('DeepLinkResolver', () {
    test('resolves documented app routes and normalizes ride links', () {
      expect(DeepLinkResolver.resolve('/rides/15'), '/rides/15');
      expect(DeepLinkResolver.resolve('/ride/15'), '/rides/15');
      expect(
        DeepLinkResolver.resolve('https://mride.app/rides/15/'),
        '/rides/15',
      );
      expect(DeepLinkResolver.resolve('/chat/9'), '/chat/9');
      expect(
        DeepLinkResolver.resolve('/subscription-chat/4'),
        '/subscription-chat/4',
      );
      expect(DeepLinkResolver.resolve('/subscriptions'), '/subscriptions');
      expect(DeepLinkResolver.resolve('/notifications'), '/notifications');
      expect(DeepLinkResolver.resolve('/unknown/path'), isNull);
      expect(DeepLinkResolver.resolve(''), isNull);
      expect(DeepLinkResolver.resolve(null), isNull);
    });
  });
}
