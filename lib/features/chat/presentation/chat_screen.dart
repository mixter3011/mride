import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/services/chat_service.dart';
import 'package:mride/core/utils/time_formatter.dart';
import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';
import 'package:mride/features/chat/presentation/chat_list_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.chatId,
    this.isSubscription = false,
    this.previousTab,
  });

  final int chatId;
  final bool isSubscription;
  final ChatToggleState? previousTab;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const List<String> _quickReplies = [
    'On my way',
    'Running 5 min late',
    'At pickup point',
  ];

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final cubit = context.read<ChatCubit>();
    if (cubit.state is ChatInitial) {
      if (widget.isSubscription) {
        cubit.loadSubscriptionChatHistory(widget.chatId);
      } else {
        cubit.loadChatHistory(widget.chatId);
      }
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _navigateBack() {
    if (context.canPop()) {
      context.pop();
    } else if (widget.previousTab != null) {
      context.go('/chat', extra: widget.previousTab);
    } else {
      context.go('/chat');
    }
  }

  void _sendText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final cubit = context.read<ChatCubit>();
    if (widget.isSubscription) {
      cubit.sendSubscriptionMessage(widget.chatId, trimmed);
    } else {
      cubit.sendMessage(widget.chatId, trimmed);
    }
    _messageController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return Scaffold(
      backgroundColor: palette[StitchColor.background],
      body: SafeArea(
        child: BlocBuilder<ChatCubit, ChatState>(
          builder: (context, state) {
            final loaded = state is ChatLoaded ? state : null;
            return Column(
              children: [
                _ThreadHeader(
                  chatId: widget.chatId,
                  isSubscription: widget.isSubscription,
                  roomInfo: loaded?.roomInfo,
                  messages: loaded?.messages ?? const [],
                  onBack: _navigateBack,
                ),
                Expanded(child: _buildBody(context, state)),
                if (loaded != null && !loaded.canSend)
                  _ReadOnlyBanner(
                    reason:
                        loaded.readOnlyReason ??
                        'Ride ended — this chat is read-only.',
                  )
                else if (loaded != null)
                  _ComposerBar(
                    controller: _messageController,
                    quickReplies: _quickReplies,
                    onQuickReply: _sendText,
                    onSend: () => _sendText(_messageController.text),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ChatState state) {
    if (state is ChatLoading || state is ChatInitial) {
      return const _ThreadSkeleton();
    }
    if (state is ChatError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(StitchSpace.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: StitchSpace.authFormWidth,
            ),
            child: ErrorState(
              title: 'Could not load messages',
              message: state.message,
              actionLabel: 'Try again',
              onRetry: () {
                final cubit = context.read<ChatCubit>();
                if (widget.isSubscription) {
                  cubit.loadSubscriptionChatHistory(widget.chatId);
                } else {
                  cubit.loadChatHistory(widget.chatId);
                }
              },
            ),
          ),
        ),
      );
    }
    if (state is ChatLoaded) {
      if (state.messages.isEmpty && state.pendingMessages.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(StitchSpace.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: StitchSpace.authFormWidth,
              ),
              child: EmptyState(
                title: 'No messages yet',
                message: state.canSend
                    ? 'Coordinate pickup timing with your co-travellers.'
                    : 'No messages were sent in this ride chat.',
                actionLabel: state.canSend
                    ? 'Say "On my way"'
                    : 'Back to Chats',
                onAction: () {
                  if (state.canSend) {
                    _sendText('On my way');
                  } else {
                    _navigateBack();
                  }
                },
              ),
            ),
          ),
        );
      }

      final totalItems = state.messages.length + state.pendingMessages.length;
      return ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(
          horizontal: StitchSpace.lg,
          vertical: StitchSpace.md,
        ),
        itemCount: totalItems,
        itemBuilder: (context, index) {
          if (index < state.messages.length) {
            final msg = state.messages[index];
            final prev = index > 0 ? state.messages[index - 1] : null;
            final showDateHeader =
                prev == null || !_isSameDay(prev.createdAt, msg.createdAt);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showDateHeader) _DateDivider(date: msg.createdAt),
                _MessageBubble(message: msg),
              ],
            );
          }

          final pending = state.pendingMessages[index - state.messages.length];
          return _PendingMessageBubble(
            pending: pending,
            onRetry: () =>
                context.read<ChatCubit>().retryMessage(pending.localId),
          );
        },
      );
    }
    return const SizedBox.shrink();
  }
}

class _ThreadHeader extends StatelessWidget {
  const _ThreadHeader({
    required this.chatId,
    required this.isSubscription,
    required this.roomInfo,
    required this.messages,
    required this.onBack,
  });

  final int chatId;
  final bool isSubscription;
  final UnifiedChatRoom? roomInfo;
  final List<ChatMessage> messages;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final participants = <int, ChatSender>{};
    for (final msg in messages) {
      participants.putIfAbsent(msg.sender.id, () => msg.sender);
    }

    final title = roomInfo != null && roomInfo!.otherUserName.trim().isNotEmpty
        ? roomInfo!.otherUserName
        : (isSubscription ? 'Recurring ride #$chatId' : 'Ride #$chatId chat');
    final subtitle = roomInfo != null
        ? '${roomInfo!.fromLocation} → ${roomInfo!.toLocation}'
        : (participants.isNotEmpty
              ? '${participants.length} participants'
              : 'Ride group chat');

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: StitchSpace.lg,
        vertical: StitchSpace.md,
      ),
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        border: Border(
          bottom: BorderSide(
            color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Row(
        children: [
          Material(
            color: palette.brightness == Brightness.light
                ? palette[StitchColor.surfaceContainerLowest]
                : palette[StitchColor.surfaceContainer],
            shape: CircleBorder(
              side: BorderSide(color: palette[StitchColor.outlineVariant]),
            ),
            child: SizedBox(
              width: StitchSpace.touchTarget,
              height: StitchSpace.touchTarget,
              child: IconButton(
                tooltip: 'Back to chats',
                icon: Icon(
                  Icons.arrow_back_rounded,
                  size: StitchSpace.navIcon,
                  color: palette[StitchColor.onSurface],
                ),
                onPressed: onBack,
              ),
            ),
          ),
          const SizedBox(width: StitchSpace.md),
          AppAvatar(
            name: title,
            avatarUrl: roomInfo?.otherUserAvatarUrl,
            size: 40,
          ),
          const SizedBox(width: StitchSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StitchText.titleMd.copyWith(
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                    ),
                    if (isSubscription) ...[
                      const SizedBox(width: StitchSpace.xs),
                      const StatusChip(
                        label: 'Repeats',
                        tone: StatusTone.primary,
                        icon: Icons.repeat_rounded,
                      ),
                    ],
                  ],
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StitchText.caption.copyWith(
                    color: palette[StitchColor.onSurfaceVariant],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateDivider extends StatelessWidget {
  const _DateDivider({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final now = DateTime.now();
    final label = _isSameDay(date, now) ? 'Today' : formatAppTime(date);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: StitchSpace.md),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette[StitchColor.surfaceContainerHigh],
            borderRadius: StitchRadius.full,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: StitchSpace.md,
              vertical: StitchSpace.xs,
            ),
            child: Text(
              label,
              style: StitchText.caption.copyWith(
                color: palette[StitchColor.onSurfaceVariant],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final isMine = message.isMine;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.78;

    return Padding(
      padding: const EdgeInsets.only(bottom: StitchSpace.md),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            AppAvatar(
              name: message.sender.fullName,
              avatarUrl: message.sender.avatarUrl,
              size: 28,
            ),
            const SizedBox(width: StitchSpace.sm),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubbleWidth),
            child: Column(
              crossAxisAlignment: isMine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (!isMine && message.sender.fullName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(
                      left: StitchSpace.xs,
                      bottom: StitchSpace.xs,
                    ),
                    child: Text(
                      message.sender.fullName,
                      style: StitchText.labelMd.copyWith(
                        color: palette[StitchColor.onSurfaceVariant],
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: StitchSpace.lg,
                    vertical: StitchSpace.md,
                  ),
                  decoration: BoxDecoration(
                    color: isMine
                        ? palette[StitchColor.primary]
                        : (palette.brightness == Brightness.light
                              ? palette[StitchColor.surfaceContainerLowest]
                              : palette[StitchColor.surfaceContainer]),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(isMine ? 16 : 6),
                      topRight: Radius.circular(isMine ? 6 : 16),
                      bottomLeft: const Radius.circular(16),
                      bottomRight: const Radius.circular(16),
                    ),
                    border: isMine
                        ? null
                        : Border.all(
                            color: palette[StitchColor.outlineVariant]
                                .withValues(alpha: 0.6),
                          ),
                  ),
                  child: Text(
                    message.message,
                    style: StitchText.bodyMd.copyWith(
                      color: isMine
                          ? palette[StitchColor.onPrimary]
                          : palette[StitchColor.onSurface],
                    ),
                  ),
                ),
                const SizedBox(height: StitchSpace.xs),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: StitchSpace.xs,
                  ),
                  child: Text(
                    _formatClockTime(message.createdAt),
                    style: StitchText.caption.copyWith(
                      color: palette[StitchColor.onSurfaceVariant],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingMessageBubble extends StatelessWidget {
  const _PendingMessageBubble({required this.pending, required this.onRetry});

  final PendingChatMessage pending;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final isFailed = pending.status == OutgoingDeliveryStatus.failed;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.78;

    return Padding(
      padding: const EdgeInsets.only(bottom: StitchSpace.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubbleWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: StitchSpace.lg,
                    vertical: StitchSpace.md,
                  ),
                  decoration: BoxDecoration(
                    color: isFailed
                        ? palette[StitchColor.errorContainer]
                        : palette[StitchColor.primary].withValues(alpha: 0.7),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(6),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                  child: Text(
                    pending.text,
                    style: StitchText.bodyMd.copyWith(
                      color: isFailed
                          ? palette[StitchColor.onErrorContainer]
                          : palette[StitchColor.onPrimary],
                    ),
                  ),
                ),
                const SizedBox(height: StitchSpace.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isFailed ? 'Failed to send' : 'Sending...',
                      style: StitchText.caption.copyWith(
                        color: isFailed
                            ? palette[StitchColor.error]
                            : palette[StitchColor.onSurfaceVariant],
                      ),
                    ),
                    if (isFailed) ...[
                      const SizedBox(width: StitchSpace.sm),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: StitchSpace.sm,
                          ),
                          minimumSize: const Size(
                            StitchSpace.touchTarget,
                            StitchSpace.touchTarget,
                          ),
                          foregroundColor: palette[StitchColor.primary],
                        ),
                        onPressed: onRetry,
                        child: const Text('Retry'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyBanner extends StatelessWidget {
  const _ReadOnlyBanner({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(StitchSpace.md),
      decoration: BoxDecoration(
        color: palette[StitchColor.surfaceContainer],
        border: Border(
          top: BorderSide(color: palette[StitchColor.outlineVariant]),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: StitchSpace.icon,
            color: palette[StitchColor.onSurfaceVariant],
          ),
          const SizedBox(width: StitchSpace.sm),
          Expanded(
            child: Text(
              reason,
              style: StitchText.bodyMd.copyWith(
                color: palette[StitchColor.onSurfaceVariant],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComposerBar extends StatelessWidget {
  const _ComposerBar({
    required this.controller,
    required this.quickReplies,
    required this.onQuickReply,
    required this.onSend,
  });

  final TextEditingController controller;
  final List<String> quickReplies;
  final ValueChanged<String> onQuickReply;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        StitchSpace.lg,
        StitchSpace.sm,
        StitchSpace.lg,
        StitchSpace.md,
      ),
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        border: Border(
          top: BorderSide(
            color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final reply in quickReplies) ...[
                  ActionChip(
                    label: Text(reply),
                    backgroundColor: palette.brightness == Brightness.light
                        ? palette[StitchColor.surfaceContainer]
                        : palette[StitchColor.surfaceContainerHigh],
                    labelStyle: StitchText.labelMd.copyWith(
                      color: palette[StitchColor.primary],
                    ),
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    onPressed: () => onQuickReply(reply),
                  ),
                  const SizedBox(width: StitchSpace.sm),
                ],
              ],
            ),
          ),
          const SizedBox(height: StitchSpace.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  style: StitchText.bodyMd.copyWith(
                    color: palette[StitchColor.onSurface],
                  ),
                  decoration: InputDecoration(
                    hintText: 'Message co-travellers...',
                    hintStyle: StitchText.bodyMd.copyWith(
                      color: palette[StitchColor.outline],
                    ),
                    filled: true,
                    fillColor: palette.brightness == Brightness.light
                        ? palette[StitchColor.surfaceContainerLow]
                        : palette[StitchColor.surfaceContainerHigh],
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: StitchSpace.lg,
                      vertical: StitchSpace.md,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: StitchRadius.full,
                      borderSide: BorderSide(
                        color: palette[StitchColor.outlineVariant],
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: StitchRadius.full,
                      borderSide: BorderSide(
                        color: palette[StitchColor.outlineVariant],
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: StitchRadius.full,
                      borderSide: BorderSide(
                        color: palette[StitchColor.primary],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: StitchSpace.sm),
              Semantics(
                button: true,
                label: 'Send message',
                child: Material(
                  color: palette[StitchColor.primary],
                  shape: const CircleBorder(),
                  child: SizedBox(
                    width: StitchSpace.touchTarget,
                    height: StitchSpace.touchTarget,
                    child: IconButton(
                      tooltip: 'Send message',
                      onPressed: onSend,
                      icon: Icon(
                        Icons.send_rounded,
                        size: StitchSpace.icon,
                        color: palette[StitchColor.onPrimary],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThreadSkeleton extends StatelessWidget {
  const _ThreadSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(StitchSpace.lg),
      children: const [
        SkeletonBox(height: 60, width: 220, semanticLabel: 'Loading messages'),
        SizedBox(height: StitchSpace.md),
        Align(
          alignment: Alignment.centerRight,
          child: SkeletonBox(height: 52, width: 200),
        ),
        SizedBox(height: StitchSpace.md),
        SkeletonBox(height: 68, width: 240),
      ],
    );
  }
}

bool _isSameDay(DateTime a, DateTime b) {
  final la = a.toLocal();
  final lb = b.toLocal();
  return la.year == lb.year && la.month == lb.month && la.day == lb.day;
}

String _formatClockTime(DateTime timestamp) {
  final local = timestamp.toLocal();
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '${hour12.toString().padLeft(2, '0')}:$minute $period';
}
