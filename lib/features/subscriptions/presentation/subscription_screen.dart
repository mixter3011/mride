import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/components/sidebar.dart';
import 'package:mride/features/subscriptions/presentation/bloc/subscription_cubit.dart';
import 'package:mride/features/subscriptions/presentation/bloc/subscription_state.dart';
import 'package:mride/features/subscriptions/presentation/bloc/subscription_toggle_cubit.dart';
import 'package:mride/features/subscriptions/presentation/components/subscription_card.dart';
import 'package:mride/features/subscriptions/presentation/components/subscription_toggle.dart';
import 'package:mride/shared/themes/app_colors.dart';

import 'components/subscription_form.dart';
import 'components/subscription_search.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _showCreateForm = false;

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  void _initializeScreen() {
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    final subscriptionCubit = BlocProvider.of<SubscriptionCubit>(context);
    final toggleCubit = BlocProvider.of<SubscriptionToggleCubit>(context);

    if (homeCubit.state is HomeLoaded) {
      final userId = (homeCubit.state as HomeLoaded).user.id;
      final userName = (homeCubit.state as HomeLoaded).user.name;

      final userIdInt = int.tryParse(userId);
      if (userIdInt != null) {
        subscriptionCubit.setCurrentUserId(userIdInt);
      }

      subscriptionCubit.setCurrentUserName(userName);
    }

    subscriptionCubit.loadAllSubscriptions();
    toggleCubit.switchToAll();
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _handleMenuItemTap(String menuItem) {
    switch (menuItem) {
      case 'Home':
        Navigator.pop(context);
        context.go('/home');
        break;
      case 'History':
        Navigator.pop(context);
        context.go('/history');
        break;
      case 'Inbox':
        Navigator.pop(context);
        context.go('/notifications');
        break;
      case 'Settings':
        Navigator.pop(context);
        context.go('/settings');
        break;
      case 'Subscriptions':
        Navigator.pop(context);
        break;
      case 'Chat':
        Navigator.pop(context);
        context.go('/chat');
        break;
    }
  }

  void _showCreateSubscriptionForm() {
    setState(() {
      _showCreateForm = true;
    });
  }

  void _hideCreateSubscriptionForm() {
    setState(() {
      _showCreateForm = false;
    });
  }

  void _openSearchSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SubscriptionSearchSheet(),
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
                BlocProvider.of<HomeCubit>(context).logout();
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
      floatingActionButton: !_showCreateForm
          ? FloatingActionButton.extended(
              onPressed: _showCreateSubscriptionForm,
              backgroundColor: AppColors.blue600,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text(
                'CREATE',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : null,
      body: MultiBlocListener(
        listeners: [
          BlocListener<SubscriptionCubit, SubscriptionState>(
            listener: (context, state) {
              if (state is SubscriptionError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    backgroundColor: Colors.red,
                    duration: const Duration(seconds: 3),
                  ),
                );
              } else if (state is SubscriptionActionSuccess) {
                _hideCreateSubscriptionForm();

                BlocProvider.of<SubscriptionToggleCubit>(
                  context,
                ).switchToCreated();

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    backgroundColor: Colors.green,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
          ),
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
              child: BlocBuilder<SubscriptionCubit, SubscriptionState>(
                builder: (context, subscriptionState) {
                  if (subscriptionState is SubscriptionLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (subscriptionState is SubscriptionError) {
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
                            'Failed to load subscriptions',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              subscriptionState.message,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: () {
                              BlocProvider.of<SubscriptionCubit>(
                                context,
                              ).loadAllSubscriptions();
                            },
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2B2D42),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (subscriptionState is SubscriptionLoaded) {
                    return BlocBuilder<
                      SubscriptionToggleCubit,
                      SubscriptionToggleState
                    >(
                      builder: (context, toggleState) {
                        final homeCubit = BlocProvider.of<HomeCubit>(context);
                        final currentUserId = homeCubit.state is HomeLoaded
                            ? int.tryParse(
                                (homeCubit.state as HomeLoaded).currentUserId,
                              )
                            : null;

                        final subscriptionsToShow = (() {
                          if (toggleState is SubscriptionToggleCreated) {
                            return subscriptionState.mySubscriptions;
                          } else if (toggleState
                              is SubscriptionToggleSubscribed) {
                            return subscriptionState.subscribedRides;
                          } else {
                            if (currentUserId == null) {
                              return subscriptionState.allSubscriptions;
                            }

                            final currentUserIdStr = currentUserId.toString();
                            final currentUserName =
                                homeCubit.state is HomeLoaded
                                ? (homeCubit.state as HomeLoaded).user.name
                                      .toLowerCase()
                                : '';

                            final filtered = subscriptionState.allSubscriptions
                                .where((sub) {
                                  final userIdStr = sub.subscription.userId
                                      .toString();
                                  final driverName = sub.driver.fullName
                                      .toLowerCase();

                                  final userIdMatch =
                                      userIdStr == currentUserIdStr;
                                  final nameMatch =
                                      currentUserName.isNotEmpty &&
                                      driverName == currentUserName;

                                  if (userIdMatch || nameMatch) {
                                    return false;
                                  }

                                  return true;
                                })
                                .toList();

                            return filtered;
                          }
                        })();

                        if (subscriptionsToShow.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  toggleState is SubscriptionToggleCreated
                                      ? Icons.web_stories_outlined
                                      : Icons.archive_outlined,
                                  size: 64,
                                  color: Colors.grey.shade300,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  toggleState is SubscriptionToggleCreated
                                      ? 'No subscriptions created yet'
                                      : toggleState
                                            is SubscriptionToggleSubscribed
                                      ? 'No subscriptions joined yet'
                                      : 'No subscriptions available',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return RefreshIndicator(
                          onRefresh: () async {
                            await BlocProvider.of<SubscriptionCubit>(
                              context,
                            ).loadAllSubscriptions();
                          },
                          child: ListView.builder(
                            padding: EdgeInsets.only(
                              top: MediaQuery.of(context).padding.top + 130,
                              bottom: 100,
                            ),
                            itemCount: subscriptionsToShow.length,
                            itemBuilder: (context, index) {
                              final subscription = subscriptionsToShow[index];
                              return SubscriptionCard(
                                subscription: subscription,
                                isOwner:
                                    toggleState is SubscriptionToggleCreated,
                              );
                            },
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
                        'Subscriptions',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          color: Colors.black,
                        ),
                      ),

                      const Spacer(),

                      if (!_showCreateForm)
                        GestureDetector(
                          onTap: _openSearchSheet,
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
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
                            child: const Icon(
                              Icons.search,
                              color: AppColors.blue600,
                              size: 24,
                            ),
                          ),
                        ),

                      const SizedBox(width: 8),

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
                        child: BlocBuilder<HomeCubit, HomeState>(
                          buildWhen: (previous, current) {
                            if (previous is HomeLoaded &&
                                current is HomeLoaded) {
                              return true;
                            }
                            return previous.runtimeType != current.runtimeType;
                          },
                          builder: (context, state) {
                            final homeCubit = context.read<HomeCubit>();
                            final unreadCount =
                                homeCubit.unreadNotificationCount;
                            return Stack(
                              children: [
                                IconButton(
                                  onPressed: () => context.go('/notifications'),
                                  icon: const Icon(
                                    Icons.all_inbox_outlined,
                                    color: AppColors.blue600,
                                    size: 30,
                                  ),
                                  tooltip: 'Inbox',
                                ),
                                if (unreadCount > 0)
                                  Positioned(
                                    right: 2,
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
                                        unreadCount > 99
                                            ? '99+'
                                            : '$unreadCount',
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
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SubscriptionToggleComponent(),

            if (_showCreateForm)
              GestureDetector(
                onTap: _hideCreateSubscriptionForm,
                child: Container(color: Colors.black.withOpacity(0.3)),
              ),
            if (_showCreateForm)
              CreateSubscriptionForm(onClose: _hideCreateSubscriptionForm),
          ],
        ),
      ),
    );
  }
}
