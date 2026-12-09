import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/components/sidebar.dart';
import 'package:mride/shared/themes/app_colors.dart';
import 'package:intl/intl.dart';
import 'chat_list_screen.dart';

class ChatScreen extends StatefulWidget {
  final int chatId;
  final bool isSubscription;
  final ChatToggleState? previousTab;

  const ChatScreen({
    super.key,
    required this.chatId,
    this.isSubscription = false,
    this.previousTab,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _messageFocusNode = FocusNode();
  bool _isExpired = false;

  @override
  void initState() {
    super.initState();
    _initializeChatScreen();
  }

  Future<void> _initializeChatScreen() async {
    if (!widget.isSubscription) {
      await context.read<ChatCubit>().loadChatRooms();

      final chatCubit = context.read<ChatCubit>();
      final activeChatRooms = chatCubit.getActiveChatRoomsSync();

      final isInActive = activeChatRooms.any(
        (room) => room.isRide && room.id == widget.chatId,
      );

      if (mounted) {
        setState(() {
          _isExpired = !isInActive;
        });
      }

      if (mounted) {
        context.read<ChatCubit>().loadChatHistory(widget.chatId);
      }
    } else {
      // Subscriptions don't expire
      if (mounted) {
        context.read<ChatCubit>().loadSubscriptionChatHistory(widget.chatId);
      }
    }
  }

  void _handleMenuItemTap(String menuItem) {
    Navigator.pop(context);
    switch (menuItem) {
      case 'Home':
        context.go('/home');
        break;
      case 'History':
        context.go('/history');
        break;
      case 'Inbox':
        context.go('/notifications');
        break;
      case 'Settings':
        context.go('/settings');
        break;
      case 'Subscriptions':
        context.go('/subscriptions');
        break;
      case 'Chat':
        _navigateBackToChatList();
        break;
    }
  }

  void _navigateBackToChatList() {
    if (widget.previousTab != null) {
      context.go('/chat', extra: widget.previousTab);
    } else {
      context.go('/chat');
    }
  }

  void _sendMessage() {
    if (_isExpired && !widget.isSubscription) return;

    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    if (widget.isSubscription) {
      context.read<ChatCubit>().sendSubscriptionMessage(widget.chatId, message);
    } else {
      context.read<ChatCubit>().sendMessage(widget.chatId, message);
    }

    _messageController.clear();
    _messageFocusNode.unfocus();
  }

  String _formatMessageTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inDays == 0) {
      return DateFormat('HH:mm').format(time);
    } else if (difference.inDays == 1) {
      return 'Yesterday ${DateFormat('HH:mm').format(time)}';
    } else if (difference.inDays < 7) {
      return DateFormat('EEE HH:mm').format(time);
    } else {
      return DateFormat('MMM dd, HH:mm').format(time);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _messageFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        _messageFocusNode.unfocus();
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, state) {
            if (state is HomeLoaded) {
              return CustomSidebar(
                userName: state.user.name,
                userEmail: state.user.email,
                onLogout: () {
                  Navigator.pop(context);
                  context.read<HomeCubit>().logout();
                },
                onMenuItemTap: _handleMenuItemTap,
              );
            }
            return CustomSidebar(
              userName: 'Loading...',
              userEmail: 'loading@example.com',
              onLogout: () {
                Navigator.pop(context);
                context.go('/');
              },
              onMenuItemTap: _handleMenuItemTap,
            );
          },
        ),
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.blue,
            ),
            onPressed: _navigateBackToChatList,
          ),
          title: BlocBuilder<ChatCubit, ChatState>(
            builder: (context, chatState) {
              String displayName = 'Chat';

              if (chatState is ChatLoaded || chatState is ChatSending) {
                final messages = chatState is ChatLoaded
                    ? chatState.messages
                    : (chatState as ChatSending).messages;

                if (messages.isNotEmpty) {
                  final otherUserMessage = messages.firstWhere(
                    (msg) => !msg.isMine,
                    orElse: () => messages.first,
                  );
                  displayName = otherUserMessage.sender.fullName;
                }
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    children: [
                      if (widget.isSubscription)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'SUBSCRIPTION',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: Colors.purple.shade700,
                            ),
                          ),
                        ),
                      if (_isExpired && !widget.isSubscription)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'EXPIRED',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
          actions: [
            BlocBuilder<HomeCubit, HomeState>(
              buildWhen: (previous, current) {
                if (previous is HomeLoaded && current is HomeLoaded) {
                  return true;
                }
                return previous.runtimeType != current.runtimeType;
              },
              builder: (context, state) {
                final homeCubit = context.read<HomeCubit>();
                final unreadCount = homeCubit.unreadNotificationCount;

                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.all_inbox_outlined,
                            color: Colors.blue,
                            size: 30,
                          ),
                          onPressed: () => context.go('/notifications'),
                        ),
                      ),
                      if (unreadCount > 0)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 16,
                              minHeight: 16,
                            ),
                            child: Text(
                              unreadCount > 99 ? '99+' : unreadCount.toString(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        body: MultiBlocListener(
          listeners: [
            BlocListener<HomeCubit, HomeState>(
              listener: (context, state) {
                if (state is HomeLoggedOut) {
                  context.go('/');
                }
              },
            ),
          ],
          child: Column(
            children: [
              if (_isExpired && !widget.isSubscription)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  color: Colors.orange.shade50,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: Colors.orange.shade700,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'This ride has expired. You cannot send messages.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.orange.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: BlocBuilder<ChatCubit, ChatState>(
                  builder: (context, state) {
                    if (state is ChatLoading || state is ChatRoomsLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (state is ChatError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 64,
                              color: Colors.red.shade300,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Failed to load chat',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              state.message,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: () {
                                _initializeChatScreen();
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue600,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    if (state is ChatLoaded || state is ChatSending) {
                      final messages = state is ChatLoaded
                          ? state.messages
                          : (state as ChatSending).messages;

                      if (messages.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline,
                                size: 64,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No messages yet',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _isExpired && !widget.isSubscription
                                    ? 'No chat history for this ride'
                                    : 'Start the conversation!',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (_scrollController.hasClients) {
                          _scrollController.jumpTo(
                            _scrollController.position.maxScrollExtent,
                          );
                        }
                      });

                      return ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final message = messages[index];
                          final isMe = message.isMine;
                          final showAvatar =
                              index == 0 ||
                              messages[index - 1].senderId != message.senderId;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              mainAxisAlignment: isMe
                                  ? MainAxisAlignment.end
                                  : MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (!isMe && showAvatar)
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: widget.isSubscription
                                        ? Colors.purple.shade100
                                        : Colors.blue.shade100,
                                    child: Text(
                                      message.sender.fullName[0].toUpperCase(),
                                      style: TextStyle(
                                        color: widget.isSubscription
                                            ? Colors.purple.shade700
                                            : Colors.blue.shade700,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                else if (!isMe)
                                  const SizedBox(width: 32),
                                if (!isMe) const SizedBox(width: 8),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: isMe
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                    children: [
                                      if (!isMe && showAvatar)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 8,
                                            bottom: 4,
                                          ),
                                          child: Text(
                                            message.sender.fullName,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isMe
                                              ? (widget.isSubscription
                                                    ? Colors.purple.shade600
                                                    : AppColors.blue600)
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(
                                                0.05,
                                              ),
                                              blurRadius: 5,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              message.message,
                                              style: TextStyle(
                                                color: isMe
                                                    ? Colors.white
                                                    : Colors.black87,
                                                fontSize: 15,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  _formatMessageTime(
                                                    message.createdAt,
                                                  ),
                                                  style: TextStyle(
                                                    color: isMe
                                                        ? Colors.white70
                                                        : Colors.grey.shade500,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                                if (isMe) ...[
                                                  const SizedBox(width: 4),
                                                  Icon(
                                                    Icons.done_all,
                                                    size: 14,
                                                    color: message.isRead
                                                        ? (widget.isSubscription
                                                              ? Colors
                                                                    .purple
                                                                    .shade200
                                                              : AppColors
                                                                    .blue600)
                                                        : Colors.white70,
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
                              ],
                            ),
                          );
                        },
                      );
                    }

                    return const SizedBox.shrink();
                  },
                ),
              ),
              if (!(_isExpired && !widget.isSubscription))
                Container(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: MediaQuery.of(context).padding.bottom + 12,
                  ),
                  decoration: const BoxDecoration(color: Color(0xFFF8F9FA)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                              color: Colors.grey.shade300,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: TextField(
                            controller: _messageController,
                            focusNode: _messageFocusNode,
                            decoration: const InputDecoration(
                              hintText: 'Type a message...',
                              border: InputBorder.none,
                              hintStyle: TextStyle(color: Colors.grey),
                            ),
                            maxLines: null,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      BlocBuilder<ChatCubit, ChatState>(
                        builder: (context, state) {
                          final isSending = state is ChatSending;

                          return Container(
                            decoration: BoxDecoration(
                              color: widget.isSubscription
                                  ? Colors.purple.shade600
                                  : AppColors.blue600,
                              borderRadius: BorderRadius.circular(25),
                            ),
                            child: IconButton(
                              onPressed: isSending ? null : _sendMessage,
                              icon: isSending
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.send,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: MediaQuery.of(context).padding.bottom + 12,
                  ),
                  decoration: const BoxDecoration(color: Color(0xFFF8F9FA)),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'You cannot send messages to expired rides.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
