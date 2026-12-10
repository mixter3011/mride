import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/settings/domain/entities/user_entity.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/themes/theme_cubit.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.onEditProfile,
    this.onOpenRecurringRides,
    this.onLoggedOut,
  });

  final VoidCallback? onEditProfile;
  final VoidCallback? onOpenRecurringRides;
  final VoidCallback? onLoggedOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    final cubit = context.read<SettingsCubit>();
    if (cubit.state is SettingsLoading) {
      cubit.loadUserProfile();
    }
  }

  ThemeCubit? _maybeThemeCubit(BuildContext context) {
    try {
      return context.read<ThemeCubit>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _confirmLogoutAll(BuildContext context) async {
    final cubit = context.read<SettingsCubit>();
    final palette = StitchPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette[StitchColor.surfaceContainerLowest],
        title: Text(
          'Log out of all devices?',
          style: StitchText.titleLg.copyWith(
            color: palette[StitchColor.onSurface],
          ),
        ),
        content: Text(
          'This ends your session on every phone or tablet where you are signed in.',
          style: StitchText.bodyMd.copyWith(
            color: palette[StitchColor.onSurfaceVariant],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette[StitchColor.error],
              foregroundColor: palette[StitchColor.onError],
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Log out all'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await cubit.logoutAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final themeCubit = _maybeThemeCubit(context);

    return BlocListener<SettingsCubit, SettingsState>(
      listener: (context, state) {
        if (state is SettingsLoggedOut) {
          if (widget.onLoggedOut != null) {
            widget.onLoggedOut!();
          } else {
            context.go('/sign-in');
          }
        }
      },
      child: Scaffold(
        backgroundColor: palette[StitchColor.background],
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  StitchSpace.lg,
                  StitchSpace.lg,
                  StitchSpace.lg,
                  StitchSpace.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Profile',
                        style: StitchText.headlineLg.copyWith(
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          StitchSpace.touchTarget,
                          StitchSpace.touchTarget,
                        ),
                        foregroundColor: palette[StitchColor.primary],
                        textStyle: StitchText.labelLg,
                      ),
                      onPressed: () {
                        if (widget.onEditProfile != null) {
                          widget.onEditProfile!();
                        } else {
                          context.push(AppShellRoutes.settings);
                        }
                      },
                      child: const Text('Edit profile'),
                    ),
                    const NotificationBellButton(),
                  ],
                ),
              ),
              Expanded(
                child: BlocBuilder<SettingsCubit, SettingsState>(
                  builder: (context, state) {
                    if (state is SettingsLoading) {
                      return const _ProfileSkeleton();
                    }
                    if (state is SettingsError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(StitchSpace.lg),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: StitchSpace.authFormWidth,
                            ),
                            child: ErrorState(
                              title: 'Could not load profile',
                              message: state.message,
                              actionLabel: 'Try again',
                              onRetry: () => context
                                  .read<SettingsCubit>()
                                  .loadUserProfile(),
                            ),
                          ),
                        ),
                      );
                    }
                    if (state is SettingsLoaded) {
                      return RefreshIndicator(
                        onRefresh: () =>
                            context.read<SettingsCubit>().loadUserProfile(),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            StitchSpace.lg,
                            StitchSpace.xs,
                            StitchSpace.lg,
                            StitchSpace.xl,
                          ),
                          children: [
                            _IdentityCard(user: state.user),
                            const SizedBox(height: StitchSpace.lg),
                            _SectionLabel(label: 'Commute & Saved places'),
                            const SizedBox(height: StitchSpace.sm),
                            _GroupedCard(
                              children: [
                                _ActionRow(
                                  icon: Icons.repeat_rounded,
                                  iconColor: palette[StitchColor.primary],
                                  title: 'Recurring rides',
                                  subtitle: 'Manage scheduled carpool repeats',
                                  onTap: () {
                                    if (widget.onOpenRecurringRides != null) {
                                      widget.onOpenRecurringRides!();
                                    } else {
                                      context.push(
                                        AppShellRoutes.subscriptions,
                                      );
                                    }
                                  },
                                ),
                                if (state.savedPlaces.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(
                                      StitchSpace.lg,
                                    ),
                                    child: Text(
                                      'No saved places yet.',
                                      style: StitchText.bodyMd.copyWith(
                                        color:
                                            palette[StitchColor
                                                .onSurfaceVariant],
                                      ),
                                    ),
                                  )
                                else
                                  for (final place in state.savedPlaces)
                                    _ActionRow(
                                      icon:
                                          place.label.toLowerCase().contains(
                                            'campus',
                                          )
                                          ? Icons.school_rounded
                                          : Icons.location_on_rounded,
                                      iconColor:
                                          place.label.toLowerCase().contains(
                                            'campus',
                                          )
                                          ? palette[StitchColor.success]
                                          : palette[StitchColor.primary],
                                      title: place.label,
                                      subtitle: place.address,
                                    ),
                              ],
                            ),
                            const SizedBox(height: StitchSpace.lg),
                            _SectionLabel(label: 'Preferences'),
                            const SizedBox(height: StitchSpace.sm),
                            _GroupedCard(
                              children: [_DarkThemeRow(themeCubit: themeCubit)],
                            ),
                            const SizedBox(height: StitchSpace.lg),
                            AppButton(
                              label: 'Log out',
                              secondary: true,
                              onPressed: () =>
                                  context.read<SettingsCubit>().logout(),
                            ),
                            const SizedBox(height: StitchSpace.sm),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(
                                  double.infinity,
                                  StitchSpace.touchTarget,
                                ),
                                foregroundColor: palette[StitchColor.error],
                                textStyle: StitchText.labelLg,
                              ),
                              onPressed: () => _confirmLogoutAll(context),
                              child: const Text('Log out of all devices'),
                            ),
                          ],
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final SettingsUserProfile user;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return ShadCard(
      padding: const EdgeInsets.all(StitchSpace.lg),
      child: Row(
        children: [
          AppAvatar(
            name: user.name,
            avatarUrl: user.avatarUrl,
            size: StitchSpace.touchTarget + StitchSpace.sm,
          ),
          const SizedBox(width: StitchSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StitchText.titleLg.copyWith(
                    color: palette[StitchColor.onSurface],
                  ),
                ),
                const SizedBox(height: StitchSpace.xs),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StitchText.bodyMd.copyWith(
                    color: palette[StitchColor.onSurfaceVariant],
                  ),
                ),
                if (user.emailVerified) ...[
                  const SizedBox(height: StitchSpace.sm),
                  const StatusChip(
                    label: 'Verified faculty',
                    tone: StatusTone.success,
                    icon: Icons.verified_rounded,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: StitchSpace.xs),
      child: Text(
        label,
        style: StitchText.labelMd.copyWith(
          color: palette[StitchColor.onSurfaceVariant],
        ),
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        borderRadius: StitchRadius.md,
        border: Border.all(
          color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
        ),
      ),
      child: ClipRRect(
        borderRadius: StitchRadius.md,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: StitchSpace.divider,
                  color: palette[StitchColor.outlineVariant].withValues(
                    alpha: 0.5,
                  ),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchSpace.lg,
            vertical: StitchSpace.md,
          ),
          child: Row(
            children: [
              Icon(icon, size: StitchSpace.icon, color: iconColor),
              const SizedBox(width: StitchSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: StitchText.titleMd.copyWith(
                        color: palette[StitchColor.onSurface],
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: StitchText.bodyMd.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: StitchSpace.icon,
                  color: palette[StitchColor.outline],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DarkThemeRow extends StatelessWidget {
  const _DarkThemeRow({required this.themeCubit});

  final ThemeCubit? themeCubit;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final isDark =
        (themeCubit?.state ?? ThemeMode.light) == ThemeMode.dark ||
        palette.brightness == Brightness.dark;

    if (themeCubit == null) {
      return _buildRow(context, isDark, null);
    }
    return BlocBuilder<ThemeCubit, ThemeMode>(
      bloc: themeCubit,
      builder: (context, mode) => _buildRow(
        context,
        mode == ThemeMode.dark,
        (enabled) => themeCubit!.setDarkMode(enabled),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    bool isDark,
    ValueChanged<bool>? onChanged,
  ) {
    final palette = StitchPalette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: StitchSpace.lg,
          vertical: StitchSpace.sm,
        ),
        child: Row(
          children: [
            Icon(
              Icons.dark_mode_rounded,
              size: StitchSpace.icon,
              color: palette[StitchColor.onSurfaceVariant],
            ),
            const SizedBox(width: StitchSpace.md),
            Expanded(
              child: Text(
                'Dark theme',
                style: StitchText.bodyLg.copyWith(
                  color: palette[StitchColor.onSurface],
                ),
              ),
            ),
            Semantics(
              label: 'Dark theme',
              toggled: isDark,
              child: Switch.adaptive(value: isDark, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(StitchSpace.lg),
      children: const [
        SkeletonBox(height: 96, semanticLabel: 'Loading profile'),
        SizedBox(height: StitchSpace.lg),
        SkeletonBox(height: 132),
        SizedBox(height: StitchSpace.lg),
        SkeletonBox(height: 64),
      ],
    );
  }
}
