import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/shared/navigation/chat_badge_cubit.dart';
import 'package:mride/shared/navigation/notification_badge_cubit.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

abstract final class AppShellRoutes {
  static const String home = '/home';
  static const String rides = '/history';
  static const String chats = '/chat';
  static const String profile = '/profile';
  static const String settings = '/settings';
  static const String notifications = '/notifications';
  static const String subscriptions = '/subscriptions';

  static AppTab tabForLocation(String location) {
    if (location.startsWith(rides)) return AppTab.rides;
    if (location.startsWith(chats)) return AppTab.chats;
    if (location.startsWith(profile) || location.startsWith(settings)) {
      return AppTab.profile;
    }
    return AppTab.home;
  }

  static String locationForTab(AppTab tab) => switch (tab) {
    AppTab.home => home,
    AppTab.rides => rides,
    AppTab.chats => chats,
    AppTab.profile => profile,
  };
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
    required this.badgeCubit,
    this.routeObserver,
    this.realtime,
    this.onTabSelected,
  });

  final String location;
  final Widget child;
  final NotificationBadgeCubit badgeCubit;
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;
  final RealtimeService? realtime;
  final ValueChanged<AppTab>? onTabSelected;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with RouteAware, WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(widget.realtime?.start());
    widget.badgeCubit.refresh();
    _refreshChatBadge();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      widget.routeObserver?.subscribe(this, route);
    }
  }

  @override
  void didPopNext() => _refreshChatBadge();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshChatBadge();
  }

  @override
  void dispose() {
    widget.routeObserver?.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _refreshChatBadge() => context.read<ChatBadgeCubit?>()?.refresh();

  void _handleTabSelected(AppTab tab) {
    if (widget.onTabSelected != null) {
      widget.onTabSelected!(tab);
      return;
    }
    final target = AppShellRoutes.locationForTab(tab);
    if (widget.location != target) {
      context.go(target);
    }
    widget.badgeCubit.refresh();
    _refreshChatBadge();
  }

  void _openMenu() => _scaffoldKey.currentState?.openDrawer();

  void _selectMenuDestination(String location, AppTab? tab) {
    _scaffoldKey.currentState?.closeDrawer();
    if (tab != null) {
      _handleTabSelected(tab);
    } else {
      context.push(location);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedTab = AppShellRoutes.tabForLocation(widget.location);

    return BlocProvider<NotificationBadgeCubit>.value(
      value: widget.badgeCubit,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: _AppMenu(
          location: widget.location,
          onSelected: _selectMenuDestination,
        ),
        drawerEnableOpenDragGesture: false,
        body: AppMenuScope(
          openMenu: _openMenu,
          isVisible: ModalRoute.isCurrentOf(context) != false,
          child: widget.child,
        ),
        bottomNavigationBar: Builder(
          builder: (context) => AppBottomNav(
            selected: selectedTab,
            unreadChats: context.watch<ChatBadgeCubit?>()?.state ?? 0,
            onSelected: _handleTabSelected,
          ),
        ),
      ),
    );
  }
}

class AppMenuScope extends InheritedWidget {
  const AppMenuScope({
    super.key,
    required this.openMenu,
    this.isVisible = true,
    required super.child,
  });

  final VoidCallback openMenu;
  final bool isVisible;

  static bool visibleOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppMenuScope>()?.isVisible ?? true;

  static VoidCallback? maybeOpenMenuOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppMenuScope>()?.openMenu;

  @override
  bool updateShouldNotify(AppMenuScope oldWidget) =>
      openMenu != oldWidget.openMenu || isVisible != oldWidget.isVisible;
}

class _AppMenu extends StatelessWidget {
  const _AppMenu({required this.location, required this.onSelected});

  final String location;
  final void Function(String location, AppTab? tab) onSelected;

  static const _items = [
    ('Home', Icons.home_rounded, AppShellRoutes.home, AppTab.home),
    (
      'My Rides',
      Icons.directions_car_rounded,
      AppShellRoutes.rides,
      AppTab.rides,
    ),
    (
      'Chats',
      Icons.chat_bubble_outline_rounded,
      AppShellRoutes.chats,
      AppTab.chats,
    ),
    (
      'Profile',
      Icons.person_outline_rounded,
      AppShellRoutes.profile,
      AppTab.profile,
    ),
    (
      'Notifications',
      Icons.notifications_none_rounded,
      AppShellRoutes.notifications,
      null,
    ),
    (
      'Recurring rides',
      Icons.repeat_rounded,
      AppShellRoutes.subscriptions,
      null,
    ),
    (
      'Account settings',
      Icons.settings_outlined,
      AppShellRoutes.settings,
      null,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Drawer(
      semanticLabel: 'Navigation menu',
      backgroundColor: palette[StitchColor.surfaceContainerLowest],
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(StitchSpace.lg),
          children: [
            Padding(
              padding: const EdgeInsets.only(
                left: StitchSpace.md,
                bottom: StitchSpace.md,
              ),
              child: Text(
                'MRIDE',
                style: StitchText.titleLg.copyWith(
                  color: palette[StitchColor.onSurface],
                ),
              ),
            ),
            for (final (label, icon, path, tab) in _items)
              ListTile(
                minTileHeight: StitchSpace.touchTarget,
                leading: Icon(icon, size: StitchSpace.navIcon),
                title: Text(label, style: StitchText.labelLg),
                shape: RoundedRectangleBorder(borderRadius: StitchRadius.md),
                iconColor: palette[StitchColor.onSurfaceVariant],
                textColor: palette[StitchColor.onSurface],
                selected:
                    tab != null &&
                    tab == AppShellRoutes.tabForLocation(location),
                selectedColor: palette[StitchColor.primary],
                selectedTileColor: palette[StitchColor.surfaceContainerLow],
                onTap: () => onSelected(path, tab),
              ),
          ],
        ),
      ),
    );
  }
}

class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({
    super.key,
    this.unreadCount,
    this.onPressed,
    this.elevated = false,
  });

  final int? unreadCount;
  final VoidCallback? onPressed;
  final bool elevated;

  Future<void> _defaultOnPressed(BuildContext context) async {
    final badgeCubit = _maybeReadBadgeCubit(context);
    await context.push(AppShellRoutes.notifications);
    badgeCubit?.refresh();
  }

  NotificationBadgeCubit? _maybeReadBadgeCubit(BuildContext context) {
    try {
      return context.read<NotificationBadgeCubit>();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (unreadCount != null) {
      return _BellButtonView(
        count: unreadCount!,
        elevated: elevated,
        onPressed: onPressed ?? () => _defaultOnPressed(context),
      );
    }

    final badgeCubit = _maybeReadBadgeCubit(context);
    if (badgeCubit == null) {
      return _BellButtonView(
        count: 0,
        elevated: elevated,
        onPressed: onPressed ?? () => _defaultOnPressed(context),
      );
    }

    return BlocBuilder<NotificationBadgeCubit, int>(
      bloc: badgeCubit,
      builder: (context, count) => _BellButtonView(
        count: count,
        elevated: elevated,
        onPressed: onPressed ?? () => _defaultOnPressed(context),
      ),
    );
  }
}

class _BellButtonView extends StatelessWidget {
  const _BellButtonView({
    required this.count,
    required this.elevated,
    required this.onPressed,
  });

  final int count;
  final bool elevated;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final label = count > 0 ? 'Notifications, $count unread' : 'Notifications';
    final badgeText = count > 99 ? '99+' : '$count';

    final button = SizedBox(
      width: StitchSpace.touchTarget,
      height: StitchSpace.touchTarget,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          IconButton(
            onPressed: onPressed,
            tooltip: label,
            icon: Icon(
              count > 0
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              size: StitchSpace.navIcon,
              color: palette[StitchColor.onSurface],
            ),
          ),
          if (count > 0)
            Positioned(
              top: StitchSpace.xs,
              right: StitchSpace.xs,
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette[StitchColor.error],
                    borderRadius: StitchRadius.full,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: StitchSpace.lg,
                      minHeight: StitchSpace.lg,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: StitchSpace.xs,
                      ),
                      child: Center(
                        child: Text(
                          badgeText,
                          style: StitchText.caption.copyWith(
                            color: palette[StitchColor.onError],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final wrapped = elevated
        ? Material(
            color: palette[StitchColor.surfaceContainerLowest],
            elevation: 2,
            borderRadius: StitchRadius.md,
            child: button,
          )
        : button;

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: wrapped,
    );
  }
}
