import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/services/chat_service.dart';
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
  final _deferredIncomingIds = <int>{};
  Set<int>? _knownMessages;

  bool get _nearLatest =>
      !_scrollController.hasClients ||
      _scrollController.offset <= StitchSpace.touchTarget;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    final cubit = context.read<ChatCubit>();
    if (cubit.state case final ChatLoaded initial) {
      _knownMessages = initial.messages.map((message) => message.id).toSet();
    } else if (cubit.state is ChatInitial) {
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

  void _sendText(String text, {bool clearDraft = false}) {
    final trimmed = text.trim();
    final cubit = context.read<ChatCubit>();
    final state = cubit.state;
    if (trimmed.isEmpty || state is! ChatLoaded || !state.canSend) return;

    unawaited(HapticFeedback.lightImpact());
    if (widget.isSubscription) {
      unawaited(cubit.sendSubscriptionMessage(widget.chatId, trimmed));
    } else {
      unawaited(cubit.sendMessage(widget.chatId, trimmed));
    }
    if (clearDraft) _messageController.clear();
    _showLatest();
  }

  void _onThreadChanged(BuildContext context, ChatState state) {
    if (state is! ChatLoaded) return;
    final previouslySeen = _knownMessages;
    _knownMessages = state.messages.map((message) => message.id).toSet();
    if (previouslySeen == null) return;
    final incoming = state.messages
        .where(
          (message) => !message.isMine && !previouslySeen.contains(message.id),
        )
        .map((message) => message.id);
    if (incoming.isEmpty) return;
    if (_nearLatest) {
      _showLatest();
    } else {
      // Hold new entries out of the layout to keep the reader's position.
      setState(() => _deferredIncomingIds.addAll(incoming));
    }
  }

  void _handleScroll() {
    if (_nearLatest && _deferredIncomingIds.isNotEmpty) _showLatest();
  }

  void _showLatest() {
    if (_deferredIncomingIds.isNotEmpty) setState(_deferredIncomingIds.clear);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) _scrollController.jumpTo(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return Scaffold(
      backgroundColor: palette[StitchColor.background],
      body: SafeArea(
        child: BlocConsumer<ChatCubit, ChatState>(
          listener: _onThreadChanged,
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
                    onSend: () =>
                        _sendText(_messageController.text, clearDraft: true),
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

      final entries = [
        for (final message in state.messages)
          if (!_deferredIncomingIds.contains(message.id))
            _ThreadEntry.sent(message),
        for (final message in state.pendingMessages)
          _ThreadEntry.pending(message),
      ]..sort((a, b) => a.date.compareTo(b.date));
      final indices = {
        for (final (index, entry) in entries.indexed)
          ValueKey(entry.id): entries.length - 1 - index,
      };
      return Stack(
        children: [
          ListView.builder(
            key: const ValueKey('chat_thread'),
            controller: _scrollController,
            reverse: true,
            padding: const EdgeInsets.symmetric(
              horizontal: StitchSpace.lg,
              vertical: StitchSpace.md,
            ),
            itemCount: entries.length,
            findChildIndexCallback: (key) => indices[key],
            itemBuilder: (context, index) {
              final i = entries.length - 1 - index;
              final entry = entries[i];
              final previous = i > 0 ? entries[i - 1] : null;
              final next = i + 1 < entries.length ? entries[i + 1] : null;
              final startsGroup = !entry.groupsWith(previous);
              final endsGroup = !entry.groupsWith(next);
              return Column(
                key: ValueKey(entry.id),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (previous == null ||
                      !_isSameDay(previous.date, entry.date))
                    _DateDivider(date: entry.date),
                  _MessageBubble(
                    entry: entry,
                    startsGroup: startsGroup,
                    endsGroup: endsGroup,
                    onRetry: state.canSend && entry.isFailed
                        ? () {
                            _showLatest();
                            unawaited(
                              context.read<ChatCubit>().retryMessage(
                                entry.pending!.localId,
                              ),
                            );
                          }
                        : null,
                  ),
                ],
              );
            },
          ),
          if (_deferredIncomingIds.isNotEmpty)
            Positioned(
              bottom: StitchSpace.md,
              left: 0,
              right: 0,
              child: Center(
                child: FilledButton.icon(
                  onPressed: _showLatest,
                  icon: const Icon(Icons.arrow_downward_rounded),
                  label: const Text('New messages'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(
                      StitchSpace.touchTarget,
                      StitchSpace.touchTarget,
                    ),
                    textStyle: StitchText.labelMd,
                  ),
                ),
              ),
            ),
        ],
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
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final String label;
    if (_isSameDay(date, now)) {
      label = 'Today';
    } else if (_isSameDay(date, yesterday)) {
      label = 'Yesterday';
    } else {
      label = MaterialLocalizations.of(context).formatShortDate(date.toLocal());
    }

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

class _ThreadEntry {
  const _ThreadEntry.sent(ChatMessage value) : message = value, pending = null;
  const _ThreadEntry.pending(PendingChatMessage value)
    : pending = value,
      message = null;

  final ChatMessage? message;
  final PendingChatMessage? pending;

  String get id =>
      pending?.localId ?? message!.clientMessageId ?? 'message_${message!.id}';
  bool get isMine => pending != null || message!.isMine;
  bool get isFailed => pending?.status == OutgoingDeliveryStatus.failed;
  String get text => pending?.text ?? message!.message;
  DateTime get date => pending?.createdAt ?? message!.createdAt;

  bool groupsWith(_ThreadEntry? other) {
    if (other == null ||
        isMine != other.isMine ||
        !_isSameDay(date, other.date)) {
      return false;
    }
    return (isMine || message?.senderId == other.message?.senderId) &&
        date.difference(other.date).abs() <= const Duration(minutes: 5);
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.entry,
    required this.startsGroup,
    required this.endsGroup,
    this.onRetry,
  });

  final _ThreadEntry entry;
  final bool startsGroup;
  final bool endsGroup;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final sender = entry.message?.sender;
    final isMine = entry.isMine;
    final body = entry.isFailed
        ? palette[StitchColor.errorContainer]
        : isMine
        ? palette[StitchColor.primary]
        : palette[StitchColor.surfaceContainerLowest];
    final foreground = entry.isFailed
        ? palette[StitchColor.onErrorContainer]
        : palette[isMine ? StitchColor.onPrimary : StitchColor.onSurface];
    final caption = StitchText.caption.copyWith(
      color:
          palette[entry.isFailed
              ? StitchColor.error
              : StitchColor.onSurfaceVariant],
    );
    const avatarSize = StitchSpace.xl + StitchSpace.xs;

    return Padding(
      padding: EdgeInsets.only(
        bottom: endsGroup ? StitchSpace.md : StitchSpace.xs,
      ),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            SizedBox(
              width: avatarSize,
              child: endsGroup && sender != null
                  ? AppAvatar(
                      name: sender.fullName,
                      avatarUrl: sender.avatarUrl,
                      size: avatarSize,
                    )
                  : null,
            ),
            const SizedBox(width: StitchSpace.sm),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.78,
              ),
              child: Column(
                crossAxisAlignment: isMine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  if (startsGroup &&
                      !isMine &&
                      sender != null &&
                      sender.fullName.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(
                        left: StitchSpace.xs,
                        bottom: StitchSpace.xs,
                      ),
                      child: Text(
                        sender.fullName,
                        style: StitchText.labelMd.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                    ),
                  Semantics(
                    onLongPressHint: 'Copy message',
                    child: GestureDetector(
                      onLongPress: () =>
                          Clipboard.setData(ClipboardData(text: entry.text)),
                      child: CustomPaint(
                        painter: _BubblePainter(
                          color: body,
                          outline: isMine
                              ? null
                              : palette[StitchColor.outlineVariant],
                          tail: !endsGroup
                              ? null
                              : isMine
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: StitchSpace.lg,
                            vertical: StitchSpace.md,
                          ),
                          child: Text(
                            entry.text,
                            style: StitchText.bodyMd.copyWith(
                              color: foreground,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (entry.pending != null || endsGroup) ...[
                    const SizedBox(height: StitchSpace.xs),
                    Wrap(
                      alignment: isMine
                          ? WrapAlignment.end
                          : WrapAlignment.start,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: StitchSpace.sm,
                      children: [
                        Text(
                          entry.pending == null
                              ? '${_formatClockTime(entry.date)}${entry.message?.clientMessageId == null ? '' : ' · Sent'}'
                              : entry.isFailed
                              ? 'Failed to send'
                              : 'Sending...',
                          style: caption,
                        ),
                        if (onRetry != null)
                          TextButton(
                            style: TextButton.styleFrom(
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
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({required this.color, this.outline, this.tail});

  final Color color;
  final Color? outline;
  final TextDirection? tail;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = StitchRadius.lg.topLeft;
    var path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, radius));
    final side = tail;
    if (side != null) {
      final edge = side == TextDirection.rtl ? size.width : 0.0;
      final sign = side == TextDirection.rtl ? 1 : -1;
      final tip = Path()
        ..moveTo(edge - sign * StitchSpace.sm, size.height - StitchSpace.md)
        ..quadraticBezierTo(
          edge,
          size.height - StitchSpace.sm,
          edge + sign * StitchSpace.xs,
          size.height,
        )
        ..quadraticBezierTo(
          edge,
          size.height,
          edge - sign * StitchSpace.md,
          size.height - StitchSpace.xs,
        )
        ..close();
      path = Path.combine(PathOperation.union, path, tip);
    }
    canvas.drawPath(path, Paint()..color = color);
    if (outline case final Color border) {
      canvas.drawPath(
        path,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = StitchSpace.divider,
      );
    }
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      color != oldDelegate.color ||
      outline != oldDelegate.outline ||
      tail != oldDelegate.tail;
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
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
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
              TextFieldTapRegion(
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
