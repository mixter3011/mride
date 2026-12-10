import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

enum HomeMode { request, offer }

/// Floating Request | Offer control with the notification bell.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: StitchSpace.lg),
      child: Row(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: StitchRadius.md,
                boxShadow: [
                  BoxShadow(
                    color: palette[StitchColor.onSurface].withValues(
                      alpha: 0.08,
                    ),
                    blurRadius: StitchSpace.md,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: BlocBuilder<ToggleCubit, ToggleState>(
                builder: (context, state) {
                  final mode =
                      state is ToggleOffer || state is ToggleOfferClosing
                      ? HomeMode.offer
                      : HomeMode.request;
                  return AppSegmentedControl<HomeMode>(
                    options: const {
                      HomeMode.request: 'Request',
                      HomeMode.offer: 'Offer',
                    },
                    selected: mode,
                    onSelected: (next) {
                      final cubit = context.read<ToggleCubit>();
                      if (next == HomeMode.offer) {
                        cubit.switchToOffer();
                      } else {
                        cubit.switchToRequest();
                      }
                    },
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: StitchSpace.sm),
          const NotificationBellButton(elevated: true),
        ],
      ),
    );
  }
}
