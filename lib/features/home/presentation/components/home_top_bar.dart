import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

enum HomeMode { request, offer }

/// Floating Home controls above the map and ride sheets.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final openMenu = AppMenuScope.maybeOpenMenuOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: StitchSpace.lg),
      child: Row(
        children: [
          if (openMenu != null) ...[
            Material(
              color: palette[StitchColor.surfaceContainerLowest],
              elevation: 2,
              borderRadius: StitchRadius.md,
              child: SizedBox.square(
                dimension: StitchSpace.touchTarget,
                child: IconButton(
                  tooltip: 'Open navigation menu',
                  onPressed: openMenu,
                  icon: Icon(
                    Icons.menu_rounded,
                    size: StitchSpace.navIcon,
                    color: palette[StitchColor.onSurface],
                  ),
                ),
              ),
            ),
            const SizedBox(width: StitchSpace.sm),
          ],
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
                  final mode = state is ToggleOffer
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
