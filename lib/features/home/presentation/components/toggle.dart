import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lottie/lottie.dart';
import 'package:mride/shared/themes/app_colors.dart';
import 'dart:ui';
import '../bloc/toggle_cubit.dart';

class ToggleComponent extends StatelessWidget {
  const ToggleComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ToggleCubit, ToggleState>(
      builder: (context, state) {
        final cubit = context.read<ToggleCubit>();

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
                        onTap: () => cubit.switchToOffer(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: state is ToggleOffer
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Offer',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: state is ToggleOffer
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
                        onTap: () => cubit.switchToRequest(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: state is ToggleRequest
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Request',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: state is ToggleRequest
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

            if (state is ToggleAnimating)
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
