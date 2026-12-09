import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/shared/themes/app_colors.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';

class HeaderComponent extends StatelessWidget {
  final VoidCallback onMenuPressed;
  final VoidCallback onNotifPressed;

  const HeaderComponent({
    super.key,
    required this.onMenuPressed,
    required this.onNotifPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 10,
      right: 10,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: onMenuPressed,
              icon: const Icon(Icons.menu, color: Colors.black, size: 20),
              tooltip: 'Menu',
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: BlocBuilder<HomeCubit, HomeState>(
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
          ),
        ],
      ),
    );
  }
}
