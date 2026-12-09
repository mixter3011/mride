import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lottie/lottie.dart';
import 'package:mride/features/history/presentation/bloc/history_toggle_cubit.dart';

import '../../../../shared/themes/app_colors.dart';

class HistoryToggleComponent extends StatelessWidget {
  const HistoryToggleComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HistoryToggleCubit, HistoryToggleState>(
      builder: (context, state) {
        final cubit = context.read<HistoryToggleCubit>();

        return Stack(
          children: [
            Positioned(
              top: MediaQuery.of(context).padding.top + 20,
              left: 70,
              right: 70,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.blue600.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => cubit.switchToCreated(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: state is HistoryToggleCreated
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Created',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: state is HistoryToggleCreated
                                  ? AppColors.blue600.withOpacity(0.8)
                                  : Colors.white.withOpacity(0.5),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => cubit.switchToJoined(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: state is HistoryToggleJoined
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Joined',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: state is HistoryToggleJoined
                                  ? AppColors.blue600.withOpacity(0.8)
                                  : Colors.white.withOpacity(0.8),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (state is HistoryToggleAnimating)
              Positioned.fill(
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                    child: Container(
                      color: Colors.white.withOpacity(0.3),
                      child: Center(
                        child: SizedBox(
                          width: 120,
                          height: 120,
                          child: Lottie.asset(
                            'assets/lottie/splash.json',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
