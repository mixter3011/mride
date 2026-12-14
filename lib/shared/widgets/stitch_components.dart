import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../themes/shad_theme.dart';

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.avatarUrl,
    this.size = StitchSpace.touchTarget,
  });

  final String name;
  final String? avatarUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    final initials = words
        .take(2)
        .map((word) => word.characters.first)
        .join()
        .toUpperCase();
    final foreground = palette[StitchColor.onSecondaryContainer];
    final fallback = Center(
      child: initials.isEmpty
          ? Icon(Icons.person_rounded, color: foreground)
          : Text(
              initials,
              style: StitchText.labelLg.copyWith(color: foreground),
            ),
    );
    final uri = Uri.tryParse(avatarUrl?.trim() ?? '');
    final hasImage =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;

    return Semantics(
      image: true,
      label: name.trim().isEmpty ? 'Profile photo' : 'Profile photo of $name',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: ColoredBox(
            color: palette[StitchColor.secondaryContainer],
            child: hasImage
                ? Image.network(
                    uri.toString(),
                    fit: BoxFit.cover,
                    frameBuilder: (context, child, frame, synchronous) =>
                        frame == null && !synchronous ? fallback : child,
                    errorBuilder: (context, error, stackTrace) => fallback,
                  )
                : fallback,
          ),
        ),
      ),
    );
  }
}

enum StatusTone {
  neutral(StitchColor.surfaceContainer, StitchColor.onSurfaceVariant),
  primary(StitchColor.secondaryContainer, StitchColor.onSecondaryContainer),
  success(StitchColor.successContainer, StitchColor.onSuccessContainer),
  warning(StitchColor.warningContainer, StitchColor.onWarningContainer),
  error(StitchColor.errorContainer, StitchColor.onErrorContainer);

  const StatusTone(this.background, this.foreground);

  final StitchColor background;
  final StitchColor foreground;
}

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.icon,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final foreground = palette[tone.foreground];
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: StitchRadius.full,
          color: palette[tone.background],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchSpace.md,
            vertical: StitchSpace.xs,
          ),
          child: Wrap(
            spacing: StitchSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (icon != null)
                Icon(icon, color: foreground, size: StitchSpace.lg),
              Text(
                label,
                style: StitchText.labelMd.copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    const minimum = Size(StitchSpace.touchTarget, StitchSpace.touchTarget);
    const padding = EdgeInsets.symmetric(
      horizontal: StitchSpace.xl,
      vertical: StitchSpace.md,
    );
    const shape = RoundedRectangleBorder(borderRadius: StitchRadius.md);
    final primary = palette[StitchColor.primary];

    if (secondary) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          backgroundColor: palette.brightness == Brightness.light
              ? palette[StitchColor.surfaceContainerLowest]
              : palette[StitchColor.surfaceContainerLow],
          side: BorderSide(color: palette[StitchColor.outlineVariant]),
          minimumSize: minimum,
          padding: padding,
          shape: shape,
          textStyle: StitchText.labelLg,
        ),
        child: Text(label, textAlign: TextAlign.center),
      );
    }

    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: palette[StitchColor.onPrimary],
        minimumSize: minimum,
        padding: padding,
        shape: shape,
        textStyle: StitchText.labelLg,
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

class AppInput extends StatelessWidget {
  const AppInput({
    super.key,
    required this.label,
    this.icon,
    this.controller,
    this.keyboardType,
    this.obscureText = false,
    this.onChanged,
    this.hint,
    this.trailing,
    this.labelAction,
    this.validator,
  });

  final String label;
  final IconData? icon;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final String? hint;
  final Widget? trailing;
  final Widget? labelAction;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final labelText = ExcludeSemantics(
      child: Text(
        label,
        style: StitchText.labelMd.copyWith(
          color: palette[StitchColor.onSurfaceVariant],
        ),
      ),
    );
    return FormField<String>(
      validator: validator == null
          ? null
          : (value) => validator!(controller?.text ?? value),
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (labelAction == null) ...[
            labelText,
            const SizedBox(height: StitchSpace.xs),
          ] else
            Row(
              children: [
                Expanded(child: labelText),
                labelAction!,
              ],
            ),
          Semantics(
            label: label,
            child: ShadInput(
              controller: controller,
              keyboardType: keyboardType,
              textInputAction: keyboardType?.index == TextInputType.number.index
                  ? TextInputAction.done
                  : null,
              obscureText: obscureText,
              onChanged: (value) {
                field.didChange(value);
                onChanged?.call(value);
              },
              placeholder: hint == null ? null : Text(hint!),
              trailing: trailing,
              leading: icon == null
                  ? null
                  : Icon(
                      icon,
                      size: StitchSpace.icon,
                      color: palette[StitchColor.outline],
                    ),
              constraints: const BoxConstraints(
                minHeight: StitchSpace.touchTarget - 2 * StitchSpace.divider,
              ),
              style: StitchText.bodyLg.copyWith(
                color: palette[StitchColor.onSurface],
              ),
              placeholderStyle: StitchText.bodyLg.copyWith(
                color: palette[StitchColor.onSurfaceVariant],
              ),
              padding: EdgeInsets.symmetric(
                horizontal:
                    (icon == null ? StitchSpace.md : StitchSpace.lg) -
                    StitchSpace.divider,
              ),
              inputPadding: const EdgeInsets.symmetric(
                vertical: StitchSpace.md - StitchSpace.divider,
              ),
              gap: StitchSpace.xxxl - StitchSpace.lg - StitchSpace.icon,
              decoration: ShadDecoration(
                color: palette[StitchColor.surfaceContainerLow],
                border: ShadBorder.all(
                  color: palette[StitchColor.outlineVariant],
                  radius: StitchRadius.md,
                  width: StitchSpace.divider,
                ),
                focusedBorder: ShadBorder.all(
                  color: palette[StitchColor.primary],
                  radius: StitchRadius.md,
                  width: StitchSpace.divider,
                ),
                secondaryBorder: ShadBorder.none,
                secondaryFocusedBorder: ShadBorder.all(
                  color: palette[StitchColor.primary].withValues(alpha: 0.2),
                  radius: StitchRadius.md,
                  width: 2 * StitchSpace.divider,
                ),
                disableSecondaryBorder: false,
              ),
            ),
          ),
          if (field.errorText case final error?) ...[
            const SizedBox(height: StitchSpace.xs),
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: StitchText.bodyMd.copyWith(
                  color: palette[StitchColor.error],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.illustration,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final Widget? illustration;

  @override
  Widget build(BuildContext context) => _StateCard(
    title: title,
    message: message,
    leading: illustration ?? const Icon(Icons.directions_car_rounded),
    action: AppButton(label: actionLabel, onPressed: onAction),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onRetry,
    this.icon = Icons.error_outline_rounded,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) => _StateCard(
    title: title,
    message: message,
    leading: Icon(icon, color: StitchPalette.of(context)[StitchColor.error]),
    action: AppButton(label: actionLabel, onPressed: onRetry, secondary: true),
  );
}

class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.title,
    required this.message,
    required this.leading,
    required this.action,
  });

  final String title;
  final String message;
  final Widget leading;
  final Widget action;

  @override
  Widget build(BuildContext context) => ShadCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: leading),
        const SizedBox(height: StitchSpace.sm),
        Text(title, style: StitchText.titleLg),
        const SizedBox(height: StitchSpace.xs),
        Text(message, style: StitchText.bodyMd),
        const SizedBox(height: StitchSpace.md),
        action,
      ],
    ),
  );
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    required this.height,
    this.width,
    this.semanticLabel,
  });

  final double height;
  final double? width;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Semantics(
      label: semanticLabel,
      liveRegion: semanticLabel != null,
      child: SizedBox(
        height: height,
        width: width ?? double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: StitchRadius.sm,
            color: palette[StitchColor.surfaceContainerHigh],
          ),
        ),
      ),
    );
  }
}

class AppRideCard extends StatelessWidget {
  const AppRideCard({
    super.key,
    required this.route,
    required this.departure,
    this.status,
    this.avatar,
    this.price,
    this.details,
    this.action,
  });

  final String route;
  final String departure;
  final StatusChip? status;
  final AppAvatar? avatar;
  final String? price;
  final String? details;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return ShadCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (avatar != null || status != null || price != null)
            Wrap(
              spacing: StitchSpace.sm,
              runSpacing: StitchSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (avatar case final avatar?) avatar,
                if (status case final status?) status,
                if (price case final price?)
                  Text(
                    price,
                    style: StitchText.labelLg.copyWith(
                      color: palette[StitchColor.primary],
                    ),
                  ),
              ],
            ),
          const SizedBox(height: StitchSpace.xs),
          Text(route, style: StitchText.titleMd),
          Text(
            departure,
            style: StitchText.bodyMd.copyWith(
              color: palette[StitchColor.onSurfaceVariant],
            ),
          ),
          if (details case final details?)
            Text(details, style: StitchText.bodyMd),
          if (action case final action?) ...[
            const SizedBox(height: StitchSpace.sm),
            action,
          ],
        ],
      ),
    );
  }
}

class AppNotificationTile extends StatelessWidget {
  const AppNotificationTile({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.timestamp,
    this.unread = false,
    this.tone = StatusTone.primary,
    this.onTap,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? timestamp;
  final bool unread;
  final StatusTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final muted = palette[StitchColor.onSurfaceVariant];

    return Semantics(
      label: unread ? 'Unread notification' : null,
      child: Material(
        color: unread
            ? palette[StitchColor.surfaceContainerLow]
            : palette[StitchColor.surfaceContainerLowest],
        borderRadius: StitchRadius.md,
        child: InkWell(
          onTap: onTap,
          borderRadius: StitchRadius.md,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: StitchSpace.touchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.all(StitchSpace.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette[tone.background],
                      borderRadius: StitchRadius.sm,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(StitchSpace.sm),
                      child: Icon(
                        icon,
                        size: StitchSpace.icon,
                        color: palette[tone.foreground],
                      ),
                    ),
                  ),
                  const SizedBox(width: StitchSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: StitchText.labelLg),
                        Text(
                          message,
                          style: StitchText.bodyMd.copyWith(color: muted),
                        ),
                        if (timestamp case final timestamp?)
                          Text(
                            timestamp,
                            style: StitchText.caption.copyWith(color: muted),
                          ),
                      ],
                    ),
                  ),
                  if (unread)
                    Icon(
                      Icons.circle,
                      size: StitchSpace.badgeDot,
                      color: palette[StitchColor.primary],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppSegmentedControl<T> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Material(
      color: palette[StitchColor.surfaceContainer],
      borderRadius: StitchRadius.md,
      child: Padding(
        padding: const EdgeInsets.all(StitchSpace.xs),
        child: Row(
          children: [
            for (final option in options.entries)
              Expanded(
                child: Semantics(
                  selected: option.key == selected,
                  button: true,
                  child: InkWell(
                    borderRadius: StitchRadius.sm,
                    onTap: () => onSelected(option.key),
                    child: AnimatedContainer(
                      duration: StitchMotion.duration(
                        context,
                        StitchMotion.toggleSlide,
                      ),
                      curve: StitchMotion.slideCurve,
                      constraints: const BoxConstraints(
                        minHeight: StitchSpace.touchTarget,
                      ),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: StitchSpace.xs,
                        vertical: StitchSpace.sm,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: StitchRadius.sm,
                        color: option.key == selected
                            ? palette[StitchColor.primary]
                            : palette[StitchColor.surfaceContainer],
                      ),
                      child: Text(
                        option.value,
                        textAlign: TextAlign.center,
                        style: StitchText.labelMd.copyWith(
                          color: option.key == selected
                              ? palette[StitchColor.onPrimary]
                              : palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum AppTab {
  home('Home', Icons.home_outlined, Icons.home_rounded),
  rides(
    'My Rides',
    Icons.directions_car_outlined,
    Icons.directions_car_rounded,
  ),
  chats('Chats', Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded),
  profile('Profile', Icons.person_outline_rounded, Icons.person_rounded);

  const AppTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.selected,
    required this.onSelected,
    this.unreadChats = 0,
  });

  final AppTab selected;
  final ValueChanged<AppTab> onSelected;
  final int unreadChats;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final tabCount = AppTab.values.length;
    final duration = StitchMotion.duration(
      context,
      StitchMotion.navigationSlide,
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.symmetric(
        horizontal: StitchSpace.md,
        vertical: StitchSpace.sm,
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: StitchSpace.navigationMaxWidth,
          ),
          child: Material(
            color: palette[StitchColor.surfaceContainerLowest],
            elevation: StitchSpace.xs,
            clipBehavior: Clip.antiAlias,
            shape: StadiumBorder(
              side: BorderSide(color: palette[StitchColor.outlineVariant]),
            ),
            child: Padding(
              padding: const EdgeInsets.all(StitchSpace.xs),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedAlign(
                      key: const ValueKey('nav_selected_indicator'),
                      alignment: AlignmentDirectional(
                        -1 + 2 * selected.index / (tabCount - 1),
                        0,
                      ),
                      duration: duration,
                      curve: StitchMotion.slideCurve,
                      child: FractionallySizedBox(
                        widthFactor: 1 / tabCount,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette[StitchColor.secondaryContainer],
                            borderRadius: StitchRadius.full,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final tab in AppTab.values)
                            Expanded(
                              child: _NavItem(
                                key: ValueKey('nav_${tab.name}'),
                                tab: tab,
                                selected: tab == selected,
                                unread: tab == AppTab.chats ? unreadChats : 0,
                                onTap: () {
                                  if (tab != selected) {
                                    unawaited(HapticFeedback.selectionClick());
                                  }
                                  onSelected(tab);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.tab,
    required this.selected,
    required this.unread,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final color =
        palette[selected ? StitchColor.primary : StitchColor.onSurfaceVariant];
    final label = unread > 0
        ? '${tab.label}, $unread unread message${unread == 1 ? '' : 's'}'
        : tab.label;
    final icon = Icon(
      selected ? tab.selectedIcon : tab.icon,
      size: StitchSpace.navIcon,
      color: color,
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: StitchRadius.full,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: StitchSpace.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: StitchSpace.xs),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (unread > 0)
                  Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      icon,
                      PositionedDirectional(
                        top: -StitchSpace.xs,
                        start: StitchSpace.lg,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette[StitchColor.error],
                            borderRadius: StitchRadius.full,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: StitchSpace.lg,
                              minHeight: StitchSpace.lg,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: StitchSpace.xs,
                              ),
                              child: Center(
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: StitchText.caption.copyWith(
                                    color: palette[StitchColor.onError],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  icon,
                if (selected) ...[
                  const SizedBox(height: StitchSpace.xs),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: StitchSpace.xs,
                    ),
                    child: Text(
                      tab.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: StitchText.labelMd.copyWith(color: color),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
