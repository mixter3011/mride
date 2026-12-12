import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/features/home/presentation/components/home_top_bar.dart';
import 'package:mride/features/home/presentation/home_screen.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/features/rides/presentation/components/ride_offer_form.dart';
import 'package:mride/injection.dart';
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

class _UnavailableUserRepository implements UserRepository {
  @override
  Future<UserEntity> getUserProfile() async => throw Exception('Offline');

  @override
  Future<void> logout() async {}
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
  testWidgets('Home opens the ride form even if loading rides has failed', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final rideService = RideService();
    getIt.registerSingleton(rideService);
    getIt.registerSingleton(SubscriptionService());
    getIt.registerSingleton(GoogleMapsLocationService());
    getIt.registerSingleton(RoutePolylineCache(fetcher: (_, _) async => []));
    addTearDown(getIt.reset);

    final badgeCubit = NotificationBadgeCubit(_FakeNotificationRepository());
    addTearDown(badgeCubit.close);
    final router = AppRouter.createRouter(
      initialLocation: AppRouter.home,
      badgeCubit: badgeCubit,
      shellOverrides: {
        AppRouter.home: (_, _) => MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) => HomeCubit(
                _UnavailableUserRepository(),
                rideService,
                _FakeNotificationRepository(),
              ),
            ),
            BlocProvider(create: (_) => ToggleCubit()),
          ],
          child: const HomeScreen(),
        ),
      },
      topLevelOverrides: {
        AppRouter.locationSearch: (_, _) =>
            const Scaffold(body: Text('Location picker page')),
      },
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(_buildTestApp(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('Could not load Home'), findsOneWidget);
    await tester.tap(find.text('Offer'));
    await tester.pump();
    expect(find.byType(RideOfferForm), findsOneWidget);
    expect(find.text('Offer a ride'), findsOneWidget);
    final pickupTile = find.ancestor(
      of: find.text('Choose pickup location'),
      matching: find.byType(InkWell),
    );
    await tester.tap(pickupTile);
    await tester.pumpAndSettle();
    expect(find.text('Location picker page'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Request'));
    await tester.pump();
    expect(find.byType(RideOfferForm), findsNothing);
    expect(find.text('Could not load Home'), findsOneWidget);

    await tester.tap(find.text('Offer'));
    await tester.pumpAndSettle();
    expect(find.byType(RideOfferForm), findsOneWidget);
  });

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
        initialLocation: AppRouter.profile,
        badgeCubit: badgeCubit,
        shellOverrides: {
          AppRouter.profile: (_, _) => const Scaffold(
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

    testWidgets('Home opens the menu and each item opens its route', (
      tester,
    ) async {
      final badgeCubit = NotificationBadgeCubit(_FakeNotificationRepository());
      addTearDown(badgeCubit.close);
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const tabs = {
        'My Rides': AppRouter.rides,
        'Chats': AppRouter.chats,
        'Profile': AppRouter.profile,
      };
      const otherDestinations = {
        'Notifications': AppRouter.notifications,
        'Recurring rides': AppRouter.subscriptions,
        'Account settings': AppRouter.settings,
      };
      final router = AppRouter.createRouter(
        initialLocation: AppRouter.home,
        badgeCubit: badgeCubit,
        shellOverrides: {
          AppRouter.home: (_, _) => BlocProvider(
            create: (_) => ToggleCubit(),
            child: const HomeTopBar(),
          ),
          for (final location in tabs.values)
            location: (_, _) => Text('Page: $location'),
        },
        topLevelOverrides: {
          for (final location in otherDestinations.values)
            location: (_, _) => Scaffold(body: Text('Page: $location')),
        },
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(_buildTestApp(routerConfig: router));
      await tester.pumpAndSettle();
      final menu = find.byType(Drawer);
      final openMenu = find.byTooltip('Open navigation menu');
      for (final entry in {...tabs, ...otherDestinations}.entries) {
        await tester.tap(openMenu);
        await tester.pumpAndSettle();
        expect(menu, findsOneWidget);
        final item = find.descendant(of: menu, matching: find.text(entry.key));
        await tester.ensureVisible(item);
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(menu, findsNothing);
        expect(find.text('Page: ${entry.value}'), findsOneWidget);

        if (otherDestinations.containsKey(entry.key)) {
          router.pop();
        } else {
          await tester.tap(find.text('Home'));
        }
        await tester.pumpAndSettle();
      }
      await tester.tap(openMenu);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: menu, matching: find.text('Log out')),
        findsNothing,
      );
      await tester.tap(find.descendant(of: menu, matching: find.text('Home')));
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(openMenu, findsOneWidget);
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
