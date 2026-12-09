import 'package:lottie/lottie.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/chat/chat_route.dart';
import '../../features/settings/settings_route.dart';
import 'package:mride/features/home/home_routes.dart';
import 'package:mride/features/auth/auth_routes.dart';
import 'package:mride/features/history/history_routes.dart';
import 'package:mride/features/splash/presentation/splash_screen.dart';

import '../../features/subscriptions/subscription_route.dart';

class AppRouter {
  static const String splash = '/';

  static final GoRouter router = GoRouter(
    initialLocation: splash,
    routes: [
      GoRoute(
        path: splash,
        name: 'splash',
        pageBuilder: (context, state) =>
            _buildSplashPage(context, state, const SplashScreen()),
      ),
      ...authRoutes.map(
        (route) => GoRoute(
          path: route.path,
          name: route.name,
          redirect: route.redirect,
          pageBuilder: (context, state) => _buildPageWithTransition(
            context,
            state,
            route.builder!(context, state),
          ),
        ),
      ),
      ...homeRoutes.map(
        (route) => GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (context, state) => _buildPageWithTransition(
            context,
            state,
            route.builder!(context, state),
          ),
        ),
      ),
      ...historyRoutes.map(
        (route) => GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (context, state) => _buildPageWithTransition(
            context,
            state,
            route.builder!(context, state),
          ),
        ),
      ),
      ...settingsRoutes.map(
        (route) => GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (context, state) => _buildPageWithTransition(
            context,
            state,
            route.builder!(context, state),
          ),
        ),
      ),
      ...subscriptionsRoutes.map(
        (route) => GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (context, state) => _buildPageWithTransition(
            context,
            state,
            route.builder!(context, state),
          ),
        ),
      ),
      ...chatRoutes.map(
        (route) => GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (context, state) => _buildPageWithTransition(
            context,
            state,
            route.builder!(context, state),
          ),
        ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Page not found',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'The page you are looking for does not exist.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.go(splash),
              child: const Text('Go Home'),
            ),
          ],
        ),
      ),
    ),
  );

  static CustomTransitionPage _buildSplashPage(
    BuildContext context,
    GoRouterState state,
    Widget child,
  ) {
    return CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 400),
      reverseTransitionDuration: const Duration(milliseconds: 400),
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
      transitionDuration: const Duration(milliseconds: 800),
      reverseTransitionDuration: const Duration(milliseconds: 400),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return Stack(
          children: [
            if (animation.status == AnimationStatus.forward ||
                animation.status == AnimationStatus.reverse)
              Container(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Center(
                  child: SizedBox(
                    width: 100,
                    height: 100,
                    child: Lottie.asset(
                      'assets/lottie/splash.json',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            FadeTransition(
              opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: const Interval(0.3, 1.0, curve: Curves.easeInOut),
                ),
              ),
              child: SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(1.0, 0.0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: const Interval(
                          0.3,
                          1.0,
                          curve: Curves.easeInOut,
                        ),
                      ),
                    ),
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}
