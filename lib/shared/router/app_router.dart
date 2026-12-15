import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/auth/auth_routes.dart';
import 'package:mride/features/chat/chat_route.dart';
import 'package:mride/features/history/history_routes.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/home/home_routes.dart';
import 'package:mride/features/location_search/data/places_repository.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/features/location_search/presentation/bloc/location_search_cubit.dart';
import 'package:mride/features/location_search/presentation/location_search_screen.dart';
import 'package:mride/features/rides/presentation/bloc/ride_detail_cubit.dart';
import 'package:mride/features/rides/presentation/ride_detail_screen.dart';
import 'package:mride/features/settings/settings_route.dart';
import 'package:mride/features/splash/presentation/splash_screen.dart';
import 'package:mride/features/subscriptions/subscription_route.dart';
import 'package:mride/injection.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/navigation/chat_badge_cubit.dart';
import 'package:mride/shared/navigation/deep_link_resolver.dart';
import 'package:mride/shared/navigation/notification_badge_cubit.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

class AppRouter {
  static const String splash = '/';
  static const String home = AppShellRoutes.home;
  static const String rides = AppShellRoutes.rides;
  static const String chats = AppShellRoutes.chats;
  static const String profile = AppShellRoutes.profile;
  static const String settings = AppShellRoutes.settings;
  static const String notifications = AppShellRoutes.notifications;
  static const String subscriptions = AppShellRoutes.subscriptions;
  static const String locationSearch = '/location-search';

  static final GoRouter router = createRouter(
    createChatBadge: () => ChatBadgeCubit(
      getIt<ChatService>(),
      getIt<SubscriptionService>(),
      realtime: getIt<RealtimeService>(),
    ),
  );

  static GoRouter createRouter({
    String initialLocation = splash,
    NotificationBadgeCubit? badgeCubit,
    ChatBadgeCubit Function()? createChatBadge,
    WidgetBuilder? splashBuilder,
    Map<String, GoRouterWidgetBuilder>? shellOverrides,
    Map<String, GoRouterWidgetBuilder>? topLevelOverrides,
  }) {
    final homeRoute = homeRoutes.firstWhere((r) => r.path == home);
    final notificationsRoute = homeRoutes.firstWhere(
      (r) => r.path == notifications,
    );
    final historyRoute = historyRoutes.firstWhere((r) => r.path == rides);
    final chatListRoute = chatRoutes.firstWhere((r) => r.path == chats);
    final chatDetailRoutes = chatRoutes
        .where((r) => r.path != chats)
        .toList(growable: false);
    final profileRoute = settingsRoutes.firstWhere((r) => r.path == profile);
    final settingsRoute = settingsRoutes.firstWhere((r) => r.path == settings);
    final shellObserver = RouteObserver<ModalRoute<dynamic>>();

    GoRoute tabRoute({
      required String path,
      required String name,
      required GoRouterWidgetBuilder builder,
    }) {
      final effectiveBuilder = shellOverrides?[path] ?? builder;
      return GoRoute(
        path: path,
        name: name,
        pageBuilder: (context, state) => NoTransitionPage(
          key: state.pageKey,
          child: effectiveBuilder(context, state),
        ),
      );
    }

    GoRoute pushedRoute(GoRoute route) {
      final effectiveBuilder = topLevelOverrides?[route.path] ?? route.builder!;
      return GoRoute(
        path: route.path,
        name: route.name,
        redirect: route.redirect,
        pageBuilder: (context, state) => _buildPageWithTransition(
          context,
          state,
          effectiveBuilder(context, state),
        ),
      );
    }

    return GoRouter(
      initialLocation: initialLocation,
      observers: [shellObserver],
      debugLogDiagnostics: kDebugMode,
      routes: [
        GoRoute(
          path: splash,
          name: 'splash',
          pageBuilder: (context, state) => _buildSplashPage(
            context,
            state,
            splashBuilder != null
                ? splashBuilder(context)
                : const SplashScreen(),
          ),
        ),
        ...authRoutes.map(pushedRoute),
        ShellRoute(
          builder: (context, state, child) {
            final shell = AppShell(
              location: state.uri.path,
              badgeCubit: badgeCubit ?? getIt<NotificationBadgeCubit>(),
              routeObserver: shellObserver,
              realtime: getIt.isRegistered<RealtimeService>()
                  ? getIt<RealtimeService>()
                  : null,
              child: child,
            );
            if (createChatBadge == null) return shell;
            return BlocProvider(create: (_) => createChatBadge(), child: shell);
          },
          routes: [
            tabRoute(
              path: home,
              name: homeRoute.name ?? 'home',
              builder: homeRoute.builder!,
            ),
            tabRoute(
              path: rides,
              name: historyRoute.name ?? 'history',
              builder: historyRoute.builder!,
            ),
            tabRoute(
              path: chats,
              name: chatListRoute.name ?? 'chat-list',
              builder: chatListRoute.builder!,
            ),
            tabRoute(
              path: profile,
              name: profileRoute.name ?? 'profile',
              builder: profileRoute.builder!,
            ),
          ],
        ),
        pushedRoute(settingsRoute),
        pushedRoute(notificationsRoute),
        ...subscriptionsRoutes.map(pushedRoute),
        ...chatDetailRoutes.map(pushedRoute),
        GoRoute(
          path: locationSearch,
          name: 'location-search',
          pageBuilder: (context, state) {
            final args = state.extra is LocationSearchArgs
                ? state.extra as LocationSearchArgs
                : null;
            final child = topLevelOverrides?[locationSearch] != null
                ? topLevelOverrides![locationSearch]!(context, state)
                : BlocProvider(
                    create: (_) => LocationSearchCubit(
                      getIt<PlacesRepository>(),
                      locationService: getIt<GoogleMapsLocationService>(),
                      initialArgs: args,
                    ),
                    child: LocationSearchScreen(
                      initialArgs: args,
                      locationService: getIt<GoogleMapsLocationService>(),
                    ),
                  );
            return _buildPageWithTransition(context, state, child);
          },
        ),
        GoRoute(
          path: '/rides/:rideId',
          name: 'ride-detail',
          pageBuilder: (context, state) {
            final override = topLevelOverrides?['/rides/:rideId'];
            final rawId = state.pathParameters['rideId'] ?? '';
            final parsedId = int.tryParse(rawId);
            final Widget child;
            if (override != null) {
              child = override(context, state);
            } else if (parsedId == null ||
                !getIt.isRegistered<RideService>() ||
                !getIt.isRegistered<UserRepository>()) {
              child = RideDeepLinkStubScreen(rideId: rawId);
            } else {
              final initialRide = state.extra is RideData
                  ? state.extra as RideData
                  : null;
              child = BlocProvider(
                create: (_) => RideDetailCubit(
                  rideId: parsedId,
                  rideService: getIt<RideService>(),
                  userRepository: getIt<UserRepository>(),
                  routeCache: getIt.isRegistered<RoutePolylineCache>()
                      ? getIt<RoutePolylineCache>()
                      : null,
                  initialRide: initialRide,
                )..load(),
                child: RideDetailScreen(rideId: parsedId),
              );
            }
            return _buildPageWithTransition(context, state, child);
          },
        ),
      ],
      errorBuilder: (context, state) {
        final palette = StitchPalette.of(context);
        return Scaffold(
          backgroundColor: palette[StitchColor.background],
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(StitchSpace.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: StitchSpace.authFormWidth,
                  ),
                  child: ErrorState(
                    title: 'Page not found',
                    message: 'The page you are looking for does not exist.',
                    actionLabel: 'Go Home',
                    onRetry: () => context.go(home),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static CustomTransitionPage _buildSplashPage(
    BuildContext context,
    GoRouterState state,
    Widget child,
  ) {
    return CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: StitchMotion.duration(
        context,
        StitchMotion.sheetSnap,
      ),
      reverseTransitionDuration: StitchMotion.duration(
        context,
        StitchMotion.toggleSlide,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }

  static CustomTransitionPage _buildPageWithTransition(
    BuildContext context,
    GoRouterState state,
    Widget child,
  ) {
    return CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: StitchMotion.duration(
        context,
        StitchMotion.toggleSlide,
      ),
      reverseTransitionDuration: StitchMotion.duration(
        context,
        StitchMotion.toggleSlide,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: StitchMotion.stateCurve,
          ),
          child: child,
        );
      },
    );
  }
}
