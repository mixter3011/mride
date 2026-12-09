import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/subscriptions/presentation/bloc/subscription_toggle_cubit.dart';
import 'package:mride/shared/themes/app_colors.dart';

class SubscriptionToggleComponent extends StatelessWidget {
  const SubscriptionToggleComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 80,
      left: 16,
      right: 16,
      child: BlocBuilder<SubscriptionToggleCubit, SubscriptionToggleState>(
        builder: (context, state) {
          return SizedBox(
            height: 45,
            child: Row(
              children: [
                Expanded(
                  child: _buildToggleButton(
                    context,
                    'All',
                    state is SubscriptionToggleAll,
                    () => context.read<SubscriptionToggleCubit>().switchToAll(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildToggleButton(
                    context,
                    'Subscriptions',
                    state is SubscriptionToggleCreated,
                    () => context
                        .read<SubscriptionToggleCubit>()
                        .switchToCreated(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildToggleButton(
                    context,
                    'Subscribed',
                    state is SubscriptionToggleSubscribed,
                    () => context
                        .read<SubscriptionToggleCubit>()
                        .switchToSubscribed(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildToggleButton(
    BuildContext context,
    String text,
    bool isActive,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? AppColors.blue600 : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.grey.shade700,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
            fontSize: 13,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
