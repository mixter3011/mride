import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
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
    this.onTabSelected,
  });

  final String location;
  final Widget child;
  final NotificationBadgeCubit badgeCubit;
  final ValueChanged<AppTab>? onTabSelected;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  @override
  void initState() {
    super.initState();
    widget.badgeCubit.refresh();
  }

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
  }

  @override
  Widget build(BuildContext context) {
    final selectedTab = AppShellRoutes.tabForLocation(widget.location);

    return BlocProvider<NotificationBadgeCubit>.value(
      value: widget.badgeCubit,
      child: Scaffold(
        body: widget.child,
        bottomNavigationBar: AppBottomNav(
          selected: selectedTab,
          onSelected: _handleTabSelected,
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
