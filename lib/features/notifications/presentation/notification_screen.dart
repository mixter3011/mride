import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/utils/time_formatter.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/navigation/notification_badge_cubit.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.onDeepLink});

  final ValueChanged<String>? onDeepLink;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    final cubit = context.read<NotificationsCubit>();
    if (cubit.state is NotificationsInitial) {
      cubit.loadNotifications();
    }
  }

  NotificationBadgeCubit? _maybeBadgeCubit(BuildContext context) {
    try {
      return context.read<NotificationBadgeCubit>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleNotificationTap(
    BuildContext context,
    NotificationEntity item,
  ) async {
    final cubit = context.read<NotificationsCubit>();
    final badgeCubit = _maybeBadgeCubit(context);
    if (!item.isRead) {
      await cubit.markNotificationRead(item);
      final latest = cubit.state;
      if (latest is NotificationsLoaded) {
        badgeCubit?.setCount(latest.unreadCount);
      }
    }

    if (!context.mounted) return;
    final target = item.resolvedDeepLink;
    if (target != null) {
      if (widget.onDeepLink != null) {
        widget.onDeepLink!(target);
      } else {
        context.push(target);
      }
    }
  }

  Future<void> _handleMarkAllRead(BuildContext context) async {
    final cubit = context.read<NotificationsCubit>();
    final badgeCubit = _maybeBadgeCubit(context);
    await cubit.markAllAsRead();
    badgeCubit?.clear();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return Scaffold(
      backgroundColor: palette[StitchColor.background],
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                StitchSpace.lg,
                StitchSpace.lg,
                StitchSpace.lg,
                StitchSpace.md,
              ),
              child: Row(
                children: [
                  Material(
                    color: palette.brightness == Brightness.light
                        ? palette[StitchColor.surfaceContainerLow]
                        : palette[StitchColor.surfaceContainer],
                    shape: const CircleBorder(),
                    child: SizedBox(
                      width: StitchSpace.touchTarget,
                      height: StitchSpace.touchTarget,
                      child: IconButton(
                        tooltip: 'Go back',
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          size: StitchSpace.navIcon,
                          color: palette[StitchColor.onSurface],
                        ),
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(AppShellRoutes.home);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: StitchSpace.sm),
                  Expanded(
                    child: Text(
                      'Notifications',
                      style: StitchText.headlineMd.copyWith(
                        color: palette[StitchColor.onSurface],
                      ),
                    ),
                  ),
                  BlocBuilder<NotificationsCubit, NotificationsState>(
                    builder: (context, state) {
                      final hasUnread =
                          state is NotificationsLoaded && state.unreadCount > 0;
                      if (!hasUnread) return const SizedBox.shrink();
                      return TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(
                            StitchSpace.touchTarget,
                            StitchSpace.touchTarget,
                          ),
                          foregroundColor: palette[StitchColor.primary],
                          textStyle: StitchText.labelLg,
                        ),
                        onPressed: () => _handleMarkAllRead(context),
                        child: const Text('Mark all read'),
                      );
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: BlocBuilder<NotificationsCubit, NotificationsState>(
                builder: (context, state) {
                  if (state is NotificationsLoading ||
                      state is NotificationsInitial) {
                    return const _NotificationsSkeleton();
                  }
                  if (state is NotificationsError) {
                    return _CenteredWrapper(
                      child: ErrorState(
                        title: 'Could not load notifications',
                        message: state.message,
                        actionLabel: 'Try again',
                        onRetry: () => context
                            .read<NotificationsCubit>()
                            .loadNotifications(),
                      ),
                    );
                  }
                  if (state is NotificationsLoaded) {
                    if (state.notifications.isEmpty) {
                      return _CenteredWrapper(
                        child: EmptyState(
                          title: 'No notifications yet',
                          message:
                              'Ride updates, co-traveller joins, and new chat messages will appear here.',
                          actionLabel: 'Back to Home',
                          onAction: () => context.go(AppShellRoutes.home),
                        ),
                      );
                    }

                    final grouped = _groupNotifications(state.notifications);
                    return RefreshIndicator(
                      onRefresh: () => context
                          .read<NotificationsCubit>()
                          .loadNotifications(),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          StitchSpace.lg,
                          StitchSpace.xs,
                          StitchSpace.lg,
                          StitchSpace.xl,
                        ),
                        children: [
                          if (grouped.today.isNotEmpty) ...[
                            _SectionHeader(label: 'Today'),
                            const SizedBox(height: StitchSpace.sm),
                            for (final item in grouped.today) ...[
                              _NotificationCard(
                                notification: item,
                                onTap: () =>
                                    _handleNotificationTap(context, item),
                              ),
                              const SizedBox(height: StitchSpace.sm),
                            ],
                            const SizedBox(height: StitchSpace.md),
                          ],
                          if (grouped.earlier.isNotEmpty) ...[
                            _SectionHeader(label: 'Earlier'),
                            const SizedBox(height: StitchSpace.sm),
                            for (final item in grouped.earlier) ...[
                              _NotificationCard(
                                notification: item,
                                onTap: () =>
                                    _handleNotificationTap(context, item),
                              ),
                              const SizedBox(height: StitchSpace.sm),
                            ],
                          ],
                        ],
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

({List<NotificationEntity> today, List<NotificationEntity> earlier})
_groupNotifications(List<NotificationEntity> items, {DateTime? now}) {
  final localNow = (now ?? DateTime.now()).toLocal();
  final todayStart = DateTime(localNow.year, localNow.month, localNow.day);

  final today = <NotificationEntity>[];
  final earlier = <NotificationEntity>[];

  for (final item in items) {
    if (item.timestampUnknown) {
      earlier.add(item);
      continue;
    }
    final localCreated = item.createdAt.toLocal();
    if (!localCreated.isBefore(todayStart)) {
      today.add(item);
    } else {
      earlier.add(item);
    }
  }
  return (today: today, earlier: earlier);
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: StitchSpace.xs),
      child: Text(
        label,
        style: StitchText.labelMd.copyWith(
          color: palette[StitchColor.onSurfaceVariant],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final NotificationEntity notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final visual = _visualForType(notification.type, palette);
    final timestamp = notification.timestampUnknown
        ? null
        : formatAppTime(notification.createdAt);
    final isUnread = !notification.isRead;

    final backgroundColor = isUnread
        ? palette[StitchColor.primaryContainer].withValues(
            alpha: palette.brightness == Brightness.light ? 0.10 : 0.16,
          )
        : (palette.brightness == Brightness.light
              ? palette[StitchColor.surfaceContainerLowest]
              : palette[StitchColor.surfaceContainer]);

    final borderColor = isUnread
        ? palette[StitchColor.primary].withValues(alpha: 0.30)
        : palette[StitchColor.outlineVariant].withValues(alpha: 0.60);

    return Semantics(
      button: true,
      label: isUnread
          ? 'Unread notification: ${notification.title}'
          : notification.title,
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: StitchRadius.md,
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          borderRadius: StitchRadius.md,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(StitchSpace.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: StitchSpace.touchTarget,
                  height: StitchSpace.touchTarget,
                  decoration: BoxDecoration(
                    color: visual.containerColor,
                    borderRadius: StitchRadius.md,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    visual.icon,
                    size: StitchSpace.icon,
                    color: visual.iconColor,
                  ),
                ),
                const SizedBox(width: StitchSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              style: StitchText.titleMd.copyWith(
                                color: palette[StitchColor.onSurface],
                              ),
                            ),
                          ),
                          if (timestamp != null) ...[
                            const SizedBox(width: StitchSpace.sm),
                            Text(
                              timestamp,
                              style: StitchText.caption.copyWith(
                                color: isUnread
                                    ? palette[StitchColor.primary]
                                    : palette[StitchColor.onSurfaceVariant],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: StitchSpace.xs),
                      Text(
                        notification.message,
                        style: StitchText.bodyMd.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

({IconData icon, Color containerColor, Color iconColor}) _visualForType(
  String type,
  StitchPalette palette,
) {
  final lower = type.toLowerCase();
  if (lower.contains('chat') || lower.contains('message')) {
    return (
      icon: Icons.chat_bubble_rounded,
      containerColor: palette[StitchColor.primary],
      iconColor: palette[StitchColor.onPrimary],
    );
  }
  if (lower.contains('join') ||
      lower.contains('book') ||
      lower.contains('subscrib')) {
    return (
      icon: Icons.person_add_rounded,
      containerColor: palette[StitchColor.successContainer],
      iconColor: palette[StitchColor.onSuccessContainer],
    );
  }
  if (lower.contains('reminder') || lower.contains('start')) {
    return (
      icon: Icons.schedule_rounded,
      containerColor: palette[StitchColor.secondaryContainer],
      iconColor: palette[StitchColor.onSecondaryContainer],
    );
  }
  if (lower.contains('left') || lower.contains('leave')) {
    return (
      icon: Icons.person_remove_rounded,
      containerColor: palette[StitchColor.warningContainer],
      iconColor: palette[StitchColor.onWarningContainer],
    );
  }
  if (lower.contains('cancel') || lower.contains('reject')) {
    return (
      icon: Icons.event_busy_rounded,
      containerColor: palette[StitchColor.errorContainer],
      iconColor: palette[StitchColor.onErrorContainer],
    );
  }
  if (lower.contains('document')) {
    return (
      icon: Icons.description_rounded,
      containerColor: palette[StitchColor.warningContainer],
      iconColor: palette[StitchColor.onWarningContainer],
    );
  }
  return (
    icon: Icons.notifications_rounded,
    containerColor: palette[StitchColor.surfaceContainerHigh],
    iconColor: palette[StitchColor.onSurfaceVariant],
  );
}

class _NotificationsSkeleton extends StatelessWidget {
  const _NotificationsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(StitchSpace.lg),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: StitchSpace.sm),
      itemBuilder: (_, index) => SkeletonBox(
        height: 84,
        semanticLabel: index == 0 ? 'Loading notifications' : null,
      ),
    );
  }
}

class _CenteredWrapper extends StatelessWidget {
  const _CenteredWrapper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(StitchSpace.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: StitchSpace.authFormWidth,
          ),
          child: child,
        ),
      ),
    );
  }
}
