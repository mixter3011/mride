import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/settings/domain/entities/user_entity.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _profileFormKey = GlobalKey<FormState>();
  final _phoneFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _phoneCodeController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();

  bool _hydrated = false;
  bool _awaitingPhoneCode = false;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<SettingsCubit>();
    if (cubit.state is SettingsLoading) {
      cubit.loadUserProfile();
    } else if (cubit.state is SettingsLoaded) {
      _hydrate((cubit.state as SettingsLoaded).user);
    }
  }

  void _hydrate(SettingsUserProfile user) {
    if (_hydrated) return;
    _hydrated = true;
    _nameController.text = user.name;
    _emailController.text = user.email;
    _phoneController.text = user.phone ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _phoneCodeController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmLogoutAll() async {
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

  Widget _buildSessionActions(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(
          label: 'Log out',
          secondary: true,
          onPressed: context.read<SettingsCubit>().logout,
        ),
        const SizedBox(height: StitchSpace.sm),
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(double.infinity, StitchSpace.touchTarget),
            foregroundColor: palette[StitchColor.error],
            textStyle: StitchText.labelLg,
          ),
          onPressed: _confirmLogoutAll,
          child: const Text('Log out of all devices'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return BlocListener<SettingsCubit, SettingsState>(
      listener: (context, state) {
        if (state is SettingsLoaded) {
          _hydrate(state.user);
        } else if (state is ProfileUpdateSuccess) {
          _showSnack(context, 'Profile updated.');
        } else if (state is PasswordUpdateSuccess) {
          _currentPasswordController.clear();
          _newPasswordController.clear();
          _showSnack(context, 'Password updated.');
        } else if (state is PhoneVerificationSent) {
          setState(() => _awaitingPhoneCode = true);
          _showSnack(context, state.message);
        } else if (state is PhoneUpdateSuccess) {
          setState(() => _awaitingPhoneCode = false);
          _phoneCodeController.clear();
          _showSnack(context, 'Mobile number updated.');
        } else if (state is SettingsLoggedOut) {
          context.goNamed('signIn');
        } else if (state is SettingsError) {
          _showSnack(context, state.message);
        }
      },
      child: Scaffold(
        backgroundColor: palette[StitchColor.background],
        body: SafeArea(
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
                    Material(
                      color: palette.brightness == Brightness.light
                          ? palette[StitchColor.surfaceContainerLowest]
                          : palette[StitchColor.surfaceContainer],
                      shape: CircleBorder(
                        side: BorderSide(
                          color: palette[StitchColor.outlineVariant],
                        ),
                      ),
                      child: SizedBox(
                        width: StitchSpace.touchTarget,
                        height: StitchSpace.touchTarget,
                        child: IconButton(
                          tooltip: 'Back to profile',
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            size: StitchSpace.navIcon,
                            color: palette[StitchColor.onSurface],
                          ),
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go(AppShellRoutes.profile);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: StitchSpace.md),
                    Expanded(
                      child: Text(
                        'Account settings',
                        style: StitchText.headlineMd.copyWith(
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: BlocBuilder<SettingsCubit, SettingsState>(
                  builder: (context, state) {
                    if (state is SettingsLoading && !_hydrated) {
                      return ListView(
                        padding: const EdgeInsets.all(StitchSpace.lg),
                        children: const [
                          SkeletonBox(
                            height: 180,
                            semanticLabel: 'Loading account settings',
                          ),
                          SizedBox(height: StitchSpace.md),
                          SkeletonBox(height: 140),
                        ],
                      );
                    }
                    if (state is SettingsError && !_hydrated) {
                      return ListView(
                        padding: const EdgeInsets.all(StitchSpace.lg),
                        children: [
                          ErrorState(
                            title: 'Could not load settings',
                            message: state.message,
                            actionLabel: 'Try again',
                            onRetry: context
                                .read<SettingsCubit>()
                                .loadUserProfile,
                          ),
                          const SizedBox(height: StitchSpace.lg),
                          _buildSessionActions(context),
                        ],
                      );
                    }

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(
                        StitchSpace.lg,
                        StitchSpace.xs,
                        StitchSpace.lg,
                        StitchSpace.xl,
                      ),
                      children: [
                        ShadCard(
                          padding: const EdgeInsets.all(StitchSpace.lg),
                          child: Form(
                            key: _profileFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Edit profile',
                                  style: StitchText.titleLg.copyWith(
                                    color: palette[StitchColor.onSurface],
                                  ),
                                ),
                                const SizedBox(height: StitchSpace.md),
                                AppInput(
                                  label: 'Full name',
                                  icon: Icons.person_outline_rounded,
                                  controller: _nameController,
                                  validator: (value) {
                                    if (value == null ||
                                        value.trim().length < 2) {
                                      return 'Enter your full name';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: StitchSpace.md),
                                AppInput(
                                  label: 'Institute email',
                                  icon: Icons.mail_outline_rounded,
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  validator: (value) {
                                    final v = value?.trim() ?? '';
                                    if (!v.contains('@')) {
                                      return 'Enter a valid institute email';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: StitchSpace.lg),
                                AppButton(
                                  label: 'Save profile',
                                  onPressed: () {
                                    if (_profileFormKey.currentState
                                            ?.validate() ??
                                        false) {
                                      context
                                          .read<SettingsCubit>()
                                          .updateProfile(
                                            name: _nameController.text.trim(),
                                            email: _emailController.text.trim(),
                                          );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: StitchSpace.md),
                        ShadCard(
                          padding: const EdgeInsets.all(StitchSpace.lg),
                          child: Form(
                            key: _phoneFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Mobile number',
                                  style: StitchText.titleLg.copyWith(
                                    color: palette[StitchColor.onSurface],
                                  ),
                                ),
                                const SizedBox(height: StitchSpace.md),
                                AppInput(
                                  label: 'Mobile number',
                                  icon: Icons.phone_outlined,
                                  controller: _phoneController,
                                  keyboardType: TextInputType.phone,
                                  validator: (value) {
                                    if (value == null ||
                                        value.trim().length < 10) {
                                      return 'Enter a valid mobile number';
                                    }
                                    return null;
                                  },
                                ),
                                if (_awaitingPhoneCode) ...[
                                  const SizedBox(height: StitchSpace.md),
                                  AppInput(
                                    label: 'Verification code',
                                    icon: Icons.pin_outlined,
                                    controller: _phoneCodeController,
                                    keyboardType: TextInputType.number,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Enter the verification code';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                                const SizedBox(height: StitchSpace.lg),
                                AppButton(
                                  label: _awaitingPhoneCode
                                      ? 'Confirm mobile number'
                                      : 'Send verification code',
                                  secondary: !_awaitingPhoneCode,
                                  onPressed: () {
                                    if (!(_phoneFormKey.currentState
                                            ?.validate() ??
                                        false)) {
                                      return;
                                    }
                                    if (_awaitingPhoneCode) {
                                      context
                                          .read<SettingsCubit>()
                                          .confirmPhoneUpdate(
                                            newPhone: _phoneController.text
                                                .trim(),
                                            verificationCode:
                                                _phoneCodeController.text
                                                    .trim(),
                                          );
                                    } else {
                                      context
                                          .read<SettingsCubit>()
                                          .requestPhoneUpdate(
                                            newPhone: _phoneController.text
                                                .trim(),
                                          );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: StitchSpace.md),
                        ShadCard(
                          padding: const EdgeInsets.all(StitchSpace.lg),
                          child: Form(
                            key: _passwordFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Password',
                                  style: StitchText.titleLg.copyWith(
                                    color: palette[StitchColor.onSurface],
                                  ),
                                ),
                                const SizedBox(height: StitchSpace.md),
                                AppInput(
                                  label: 'Current password',
                                  icon: Icons.lock_outline_rounded,
                                  controller: _currentPasswordController,
                                  obscureText: true,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Enter your current password';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: StitchSpace.md),
                                AppInput(
                                  label: 'New password',
                                  icon: Icons.lock_reset_rounded,
                                  controller: _newPasswordController,
                                  obscureText: true,
                                  hint: 'At least 8 characters',
                                  validator: (value) {
                                    if (value == null || value.length < 8) {
                                      return 'Use at least 8 characters';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: StitchSpace.lg),
                                AppButton(
                                  label: 'Update password',
                                  secondary: true,
                                  onPressed: () {
                                    if (_passwordFormKey.currentState
                                            ?.validate() ??
                                        false) {
                                      context
                                          .read<SettingsCubit>()
                                          .updatePassword(
                                            currentPassword:
                                                _currentPasswordController.text,
                                            newPassword:
                                                _newPasswordController.text,
                                          );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: StitchSpace.lg),
                        _buildSessionActions(context),
                      ],
                    );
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
