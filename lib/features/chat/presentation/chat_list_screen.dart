import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/utils/time_formatter.dart';
import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

enum ChatToggleState { active, expired }

class ChatToggleCubit extends Cubit<ChatToggleState> {
  ChatToggleCubit() : super(ChatToggleState.active);

  void switchToActive() => emit(ChatToggleState.active);
  void switchToExpired() => emit(ChatToggleState.expired);

  ChatToggleState getCurrentState() => state;
}

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key, this.initialTab, this.onOpenRoom});

  final ChatToggleState? initialTab;
  final ValueChanged<UnifiedChatRoom>? onOpenRoom;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  late ChatToggleState _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab ?? ChatToggleState.active;
    final cubit = context.read<ChatCubit>();
    if (cubit.state is ChatInitial) {
      cubit.loadChatRooms();
    }
  }

  void _openRoom(UnifiedChatRoom room) {
    if (widget.onOpenRoom != null) {
      widget.onOpenRoom!(room);
      return;
    }
    if (room.isSubscription) {
      context.push('/subscription-chat/${room.id}');
    } else {
      context.push('/chat/${room.id}', extra: _selectedTab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return Scaffold(
      backgroundColor: palette[StitchColor.background],
      body: SafeArea(
        bottom: false,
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
                  Expanded(
                    child: Text(
                      'Chats',
                      style: StitchText.headlineLg.copyWith(
                        color: palette[StitchColor.onSurface],
                      ),
                    ),
                  ),
                  const NotificationBellButton(),
                ],
              ),
            ),
            BlocBuilder<ChatCubit, ChatState>(
              builder: (context, state) {
                final activeCount = state is ChatRoomsLoaded
                    ? state.activeChatRooms.length
                    : 0;
                final activeLabel = activeCount > 0
                    ? 'Active ($activeCount)'
                    : 'Active';
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: StitchSpace.lg,
                  ),
                  child: AppSegmentedControl<ChatToggleState>(
                    options: {
                      ChatToggleState.active: activeLabel,
                      ChatToggleState.expired: 'Expired',
                    },
                    selected: _selectedTab,
                    onSelected: (tab) => setState(() => _selectedTab = tab),
                  ),
                );
              },
            ),
            const SizedBox(height: StitchSpace.md),
            Expanded(
              child: BlocBuilder<ChatCubit, ChatState>(
                builder: (context, state) {
                  if (state is ChatRoomsLoading || state is ChatInitial) {
                    return const _ChatListSkeleton();
                  }
                  if (state is ChatRoomsError) {
                    return _CenteredWrapper(
                      child: ErrorState(
                        title: 'Could not load chats',
                        message: state.message,
                        actionLabel: 'Try again',
                        onRetry: () =>
                            context.read<ChatCubit>().loadChatRooms(),
                      ),
                    );
                  }
                  if (state is ChatRoomsLoaded) {
                    final rooms = _selectedTab == ChatToggleState.active
                        ? state.activeChatRooms
                        : state.expiredChatRooms;
                    if (rooms.isEmpty) {
                      return _CenteredWrapper(
                        child: EmptyState(
                          title: _selectedTab == ChatToggleState.active
                              ? 'No active chats'
                              : 'No expired chats',
                          message: _selectedTab == ChatToggleState.active
                              ? 'Join or offer a ride to start messaging co-travellers.'
                              : 'Completed and expired ride chats appear here as read-only.',
                          actionLabel: 'Find a ride',
                          onAction: () => context.go(AppShellRoutes.home),
                        ),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () =>
                          context.read<ChatCubit>().refreshChatRooms(),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          StitchSpace.lg,
                          StitchSpace.xs,
                          StitchSpace.lg,
                          StitchSpace.xl,
                        ),
                        itemCount: rooms.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: StitchSpace.sm),
                        itemBuilder: (context, index) => _ChatRoomTile(
                          room: rooms[index],
                          isExpiredTab: _selectedTab == ChatToggleState.expired,
                          onTap: () => _openRoom(rooms[index]),
                        ),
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

class _ChatRoomTile extends StatelessWidget {
  const _ChatRoomTile({
    required this.room,
    required this.isExpiredTab,
    required this.onTap,
  });

  final UnifiedChatRoom room;
  final bool isExpiredTab;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final hasUnread = room.unreadCount > 0;
    final statusChip = _roomStatusChip(room, isExpiredTab: isExpiredTab);
    final routeContext = _buildRouteContext(room);
    final roleLabel = room.isDriver ? 'Driver' : 'Passenger';
    final displayTitle = room.otherUserName.trim().isNotEmpty
        ? room.otherUserName
        : (room.title ?? '${room.fromLocation} → ${room.toLocation}');

    return Semantics(
      button: true,
      label: hasUnread
          ? '$displayTitle, ${room.unreadCount} unread messages'
          : displayTitle,
      child: Material(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        shape: RoundedRectangleBorder(
          borderRadius: StitchRadius.md,
          side: BorderSide(
            color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
          ),
        ),
        child: InkWell(
          borderRadius: StitchRadius.md,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(StitchSpace.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAvatar(
                  name: displayTitle,
                  avatarUrl: room.otherUserAvatarUrl,
                  size: StitchSpace.touchTarget,
                ),
                const SizedBox(width: StitchSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StitchText.titleMd.copyWith(
                                color: palette[StitchColor.onSurface],
                              ),
                            ),
                          ),
                          const SizedBox(width: StitchSpace.sm),
                          Text(
                            formatAppTime(room.lastMessageTime),
                            style: StitchText.caption.copyWith(
                              color: hasUnread
                                  ? palette[StitchColor.primary]
                                  : palette[StitchColor.onSurfaceVariant],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: StitchSpace.xs),
                      Wrap(
                        spacing: StitchSpace.xs,
                        runSpacing: StitchSpace.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          statusChip,
                          if (room.isSubscription)
                            const StatusChip(
                              label: 'Repeats',
                              tone: StatusTone.primary,
                              icon: Icons.repeat_rounded,
                            ),
                          StatusChip(
                            label: roleLabel,
                            tone: StatusTone.neutral,
                          ),
                        ],
                      ),
                      const SizedBox(height: StitchSpace.xs),
                      Text(
                        routeContext,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StitchText.caption.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                      const SizedBox(height: StitchSpace.xs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              room.lastMessage.isNotEmpty
                                  ? room.lastMessage
                                  : 'No messages yet',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StitchText.bodyMd.copyWith(
                                color: hasUnread
                                    ? palette[StitchColor.onSurface]
                                    : palette[StitchColor.onSurfaceVariant],
                              ),
                            ),
                          ),
                          if (hasUnread) ...[
                            const SizedBox(width: StitchSpace.sm),
                            Container(
                              constraints: const BoxConstraints(
                                minWidth: StitchSpace.icon,
                                minHeight: StitchSpace.icon,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: StitchSpace.xs,
                              ),
                              decoration: BoxDecoration(
                                color: palette[StitchColor.primary],
                                borderRadius: StitchRadius.full,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                room.unreadCount > 99
                                    ? '99+'
                                    : '${room.unreadCount}',
                                style: StitchText.labelMd.copyWith(
                                  color: palette[StitchColor.onPrimary],
                                ),
                              ),
                            ),
                          ],
                        ],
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

StatusChip _roomStatusChip(UnifiedChatRoom room, {required bool isExpiredTab}) {
  if (isExpiredTab || room.isExpired) {
    return const StatusChip(label: 'Ride ended', tone: StatusTone.neutral);
  }
  return switch (room.status.toLowerCase()) {
    'started' || 'in_progress' => const StatusChip(
      label: 'In progress',
      tone: StatusTone.warning,
    ),
    _ => const StatusChip(label: 'Upcoming', tone: StatusTone.primary),
  };
}

String _buildRouteContext(UnifiedChatRoom room) {
  final route = '${room.fromLocation} → ${room.toLocation}';
  if (room.departureDateTime != null) {
    return '$route • ${formatAppTime(room.departureDateTime!)}';
  }
  if (room.departureTime.trim().isNotEmpty) {
    return '$route • ${room.departureTime}';
  }
  return route;
}

class _ChatListSkeleton extends StatelessWidget {
  const _ChatListSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(StitchSpace.lg),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: StitchSpace.sm),
      itemBuilder: (_, index) => SkeletonBox(
        height: 104,
        semanticLabel: index == 0 ? 'Loading chats' : null,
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
