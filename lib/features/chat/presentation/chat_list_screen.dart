import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/components/sidebar.dart';
import 'package:mride/shared/themes/app_colors.dart';
import 'package:intl/intl.dart';
import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';

enum ChatToggleState { active, expired }

class ChatToggleCubit extends Cubit<ChatToggleState> {
  ChatToggleCubit() : super(ChatToggleState.active);

  void switchToActive() => emit(ChatToggleState.active);
  void switchToExpired() => emit(ChatToggleState.expired);

  ChatToggleState getCurrentState() => state;
}

class ChatListScreen extends StatefulWidget {
  final ChatToggleState? initialTab;

  const ChatListScreen({super.key, this.initialTab});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late ChatToggleCubit _chatToggleCubit;

  @override
  void initState() {
    super.initState();
    _chatToggleCubit = ChatToggleCubit();

    if (widget.initialTab != null) {
      if (widget.initialTab == ChatToggleState.expired) {
        _chatToggleCubit.switchToExpired();
      } else {
        _chatToggleCubit.switchToActive();
      }
    }

    final homeCubit = context.read<HomeCubit>();
    if (homeCubit.state is! HomeLoaded) {
      homeCubit.loadUserProfile();
    }

    context.read<ChatCubit>().loadChatRooms();
  }

  @override
  void dispose() {
    _chatToggleCubit.close();
    super.dispose();
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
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
        break;
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final messageDate = DateTime(time.year, time.month, time.day);

    final currentWeekStart = today.subtract(Duration(days: now.weekday - 1));

    if (messageDate.isAtSameMomentAs(today)) {
      return 'Today';
    }

    if (messageDate.isAtSameMomentAs(yesterday)) {
      return 'Yesterday';
    }

    if (messageDate.isAfter(currentWeekStart) ||
        messageDate.isAtSameMomentAs(currentWeekStart)) {
      return DateFormat('EEEE').format(time);
    }

    return DateFormat('MMM dd').format(time);
  }

  Widget _buildChatListItem({
    required String userName,
    required String lastMessage,
    required DateTime lastMessageTime,
    required int unreadCount,
    required bool isDriver,
    required bool lastMessageRead,
    bool isSubscription = false,
    String? title,
    required VoidCallback onTap,
  }) {
    final hasUnread = unreadCount > 0;

    final displayName = isSubscription && title != null && title.isNotEmpty
        ? title
        : userName;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Stack(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: isSubscription
                ? Colors.purple.shade100
                : (isDriver ? Colors.purple.shade100 : Colors.blue.shade100),
            child: isSubscription
                ? Icon(Icons.repeat, color: Colors.purple.shade700, size: 24)
                : Text(
                    userName[0].toUpperCase(),
                    style: TextStyle(
                      color: isDriver
                          ? Colors.purple.shade700
                          : Colors.blue.shade700,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
          if (hasUnread)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              displayName,
              style: TextStyle(
                fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w600,
                fontSize: 16,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isSubscription)
            Container(
              margin: const EdgeInsets.only(left: 4, right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.purple.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'SUB',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Colors.purple.shade700,
                ),
              ),
            ),
          Text(
            _formatTime(lastMessageTime),
            style: TextStyle(
              fontSize: 12,
              color: hasUnread ? AppColors.blue600 : Colors.grey.shade500,
              fontWeight: hasUnread ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Row(
            children: [
              if (isDriver && !isSubscription)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.done_all,
                    size: 16,
                    color: lastMessageRead
                        ? AppColors.blue600
                        : Colors.grey.shade400,
                  ),
                ),
              Expanded(
                child: Text(
                  lastMessage,
                  style: TextStyle(
                    fontSize: 14,
                    color: hasUnread ? Colors.black87 : Colors.grey.shade600,
                    fontWeight: hasUnread ? FontWeight.w500 : FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
        child: Stack(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF2A2A4E), Color(0xFF1A1A2E)],
                ),
              ),
            ),
            Container(
              decoration: const BoxDecoration(color: Color(0xFFF8F9FA)),
              child: BlocBuilder<ChatCubit, ChatState>(
                builder: (context, chatState) {
                  if (chatState is ChatRoomsLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (chatState is ChatRoomsError) {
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
                            'Failed to load chats',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            chatState.message,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: () {
                              context.read<ChatCubit>().loadChatRooms();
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

                  if (chatState is ChatRoomsLoaded) {
                    return BlocBuilder<ChatToggleCubit, ChatToggleState>(
                      bloc: _chatToggleCubit,
                      builder: (context, toggleState) {
                        // Get the appropriate chat rooms based on active/expired tab
                        final chatRooms = toggleState == ChatToggleState.active
                            ? chatState.activeChatRooms
                            : chatState.expiredChatRooms;

                        if (chatRooms.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline,
                                  size: 80,
                                  color: Colors.grey.shade300,
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  toggleState == ChatToggleState.active
                                      ? 'No active chats'
                                      : 'No expired chats',
                                  style: TextStyle(
                                    fontSize: 20,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  toggleState == ChatToggleState.active
                                      ? 'Join a ride or subscription to start chatting'
                                      : 'Expired chats will appear here',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder:
                              (Widget child, Animation<double> animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0.1, 0),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                );
                              },
                          child: RefreshIndicator(
                            key: ValueKey(toggleState),
                            onRefresh: () async {
                              await context.read<ChatCubit>().loadChatRooms();
                            },
                            child: ListView.separated(
                              padding: EdgeInsets.only(
                                top: MediaQuery.of(context).padding.top + 130,
                                bottom: 20,
                              ),
                              itemCount: chatRooms.length,
                              separatorBuilder: (context, index) => Divider(
                                height: 1,
                                color: Colors.grey.shade200,
                              ),
                              itemBuilder: (context, index) {
                                final chatRoom = chatRooms[index];

                                return _buildChatListItem(
                                  userName: chatRoom.otherUserName,
                                  lastMessage: chatRoom.lastMessage,
                                  lastMessageTime: chatRoom.lastMessageTime,
                                  unreadCount: chatRoom.unreadCount,
                                  isDriver: chatRoom.isDriver,
                                  lastMessageRead: chatRoom.lastMessageRead,
                                  isSubscription: chatRoom.isSubscription,
                                  title: chatRoom.title,
                                  onTap: () {
                                    if (chatRoom.isSubscription) {
                                      context.go(
                                        '/subscription-chat/${chatRoom.id}',
                                        extra: toggleState,
                                      );
                                    } else {
                                      context.go(
                                        '/chat/${chatRoom.id}',
                                        extra: toggleState,
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                          ),
                        );
                      },
                    );
                  }
                  return const Center(child: CircularProgressIndicator());
                },
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: Row(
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
                          onPressed: _openDrawer,
                          icon: const Icon(
                            Icons.menu,
                            color: Colors.black,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Text(
                        'Chats',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          color: Colors.black,
                        ),
                      ),
                      const Spacer(),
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

                          return Stack(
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
                                  onPressed: () => context.go('/notifications'),
                                  icon: const Icon(
                                    Icons.all_inbox_outlined,
                                    color: Colors.blue,
                                    size: 30,
                                  ),
                                ),
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.red,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 20,
                                      minHeight: 20,
                                    ),
                                    child: Text(
                                      unreadCount > 99 ? '99+' : '$unreadCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 60,
              left: 0,
              right: 0,
              child: BlocBuilder<ChatToggleCubit, ChatToggleState>(
                bloc: _chatToggleCubit,
                builder: (context, toggleState) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _chatToggleCubit.switchToActive(),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.all(4),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: toggleState == ChatToggleState.active
                                    ? AppColors.blue600
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Active',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: toggleState == ChatToggleState.active
                                      ? Colors.white
                                      : Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _chatToggleCubit.switchToExpired(),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.all(4),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: toggleState == ChatToggleState.expired
                                    ? AppColors.blue600
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Expired',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: toggleState == ChatToggleState.expired
                                      ? Colors.white
                                      : Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
