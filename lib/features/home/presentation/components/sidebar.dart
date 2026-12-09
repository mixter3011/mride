import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:lottie/lottie.dart';

import '../bloc/home_cubit.dart';

class CustomSidebar extends StatefulWidget {
  final String userName;
  final String userEmail;
  final VoidCallback? onLogout;
  final Function(String)? onMenuItemTap;

  const CustomSidebar({
    super.key,
    required this.userName,
    required this.userEmail,
    this.onLogout,
    this.onMenuItemTap,
  });

  String getFormattedName() {
    if (userName.trim().isEmpty) return '';
    List<String> nameParts = userName.trim().split(' ');
    if (nameParts.length == 1) {
      return nameParts[0][0].toUpperCase() +
          nameParts[0].substring(1).toLowerCase();
    }
    String firstName = nameParts.first;
    String lastName = nameParts.last;
    return '${firstName[0].toUpperCase()}${firstName.substring(1).toLowerCase()} ${lastName[0].toUpperCase()}${lastName.substring(1).toLowerCase()}';
  }

  @override
  State<CustomSidebar> createState() => _CustomSidebarState();
}

class _CustomSidebarState extends State<CustomSidebar> {
  String selectedItem = 'Dashboard';
  bool isDarkMode = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      height: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRect(
              child: Opacity(
                opacity: 0.1,
                child: Transform.translate(
                  offset: const Offset(-300, 10),
                  child: Lottie.asset(
                    'assets/lottie/auth.json',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
          Container(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.only(top: 80, left: 20, right: 20),
                  child: Column(
                    children: [
                      Text('MRIDE', style: ShadTheme.of(context).textTheme.h1),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xFF00BCD4),
                        child: Text(
                          widget.userName.isNotEmpty
                              ? widget.userName[0].toUpperCase()
                              : 'U',
                          style: ShadTheme.of(context).textTheme.h3,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.getFormattedName(),
                              style: ShadTheme.of(context).textTheme.list,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              widget.userEmail,
                              style: ShadTheme.of(context).textTheme.muted,
                              textScaleFactor: 0.9,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          child: Text(
                            'OVERVIEW',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        _buildMenuItem(
                          icon: Icons.space_dashboard_outlined,
                          title: 'Home',
                          isSelected: selectedItem == 'Home',
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/home');
                          },
                        ),
                        _buildMenuItem(
                          icon: Icons.commute_sharp,
                          title: 'History',
                          isSelected: selectedItem == 'History',
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/history');
                          },
                        ),
                        _buildMenuItem(
                          icon: Icons.card_membership_outlined,
                          title: 'Subscriptions',
                          isSelected: selectedItem == 'Subscription',
                        ),
                        _buildMenuItem(
                          icon: Icons.bubble_chart_outlined,
                          title: 'Chat',
                          isSelected: selectedItem == 'Chat',
                        ),
                        const SizedBox(height: 100),
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          child: Text(
                            'ACCOUNT',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        BlocBuilder<HomeCubit, HomeState>(
                          builder: (context, state) {
                            final unreadCount = context
                                .read<HomeCubit>()
                                .unreadNotificationCount;
                            return _buildMenuItem(
                              icon: Icons.mail_outline,
                              title: 'Inbox',
                              isSelected: selectedItem == 'Inbox',
                              badge: unreadCount > 0 ? '$unreadCount' : null,
                              onTap: () {
                                Navigator.pop(context);
                                context.go('/notifications');
                              },
                            );
                          },
                        ),
                        _buildMenuItem(
                          icon: Icons.settings_outlined,
                          title: 'Settings',
                          isSelected: selectedItem == 'Settings',
                        ),
                        _buildMenuItem(
                          icon: Icons.logout_outlined,
                          title: 'Log out',
                          isSelected: false,
                          isLogout: true,
                          onTap: widget.onLogout,
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.only(left: 20),
                          child: Row(
                            children: [
                              const Text('Switch Theme'),
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.only(left: 20),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          isDarkMode
                                              ? Icons.dark_mode
                                              : Icons.light_mode,
                                          size: 20,
                                          color: Colors.grey[600],
                                        ),
                                        const SizedBox(width: 8),
                                        Switch(
                                          value: isDarkMode,
                                          onChanged: (value) {
                                            setState(() {
                                              isDarkMode = value;
                                            });
                                          },
                                          activeColor: const Color(0xFF00BCD4),
                                        ),
                                        const SizedBox(width: 8),

                                        Icon(
                                          isDarkMode
                                              ? Icons.light_mode
                                              : Icons.dark_mode,
                                          size: 20,
                                          color: Colors.grey[400],
                                        ),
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
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required bool isSelected,
    String? badge,
    bool isLogout = false,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: InkWell(
        onTap:
            onTap ??
            () {
              setState(() {
                selectedItem = title;
              });
              widget.onMenuItemTap?.call(title);
            },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF00BCD4).withOpacity(0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isLogout
                    ? Colors.red
                    : isSelected
                    ? const Color(0xFF00BCD4)
                    : Colors.grey[600],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: isLogout
                      ? ShadTheme.of(
                          context,
                        ).textTheme.list.copyWith(color: Colors.red)
                      : ShadTheme.of(context).textTheme.list,
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00BCD4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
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
