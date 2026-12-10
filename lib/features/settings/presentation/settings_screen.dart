import 'package:flutter/material.dart';
import 'components/phone_component.dart';
import 'package:go_router/go_router.dart';
import 'components/profile_component.dart';
import 'components/location_component.dart';
import 'components/password_component.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    BlocProvider.of<SettingsCubit>(context).loadUserProfile();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return BlocListener<HomeCubit, HomeState>(
      listener: (context, state) {
        if (state is HomeLoggedOut) {
          context.go('/');
        }
      },
      child: Scaffold(
        backgroundColor: palette[StitchColor.background],
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: StitchSpace.lg,
                  vertical: StitchSpace.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Profile',
                        style: StitchText.headlineMd.copyWith(
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                    ),
                    const NotificationBellButton(),
                  ],
                ),
              ),
            ),
            Expanded(
              child: BlocBuilder<SettingsCubit, SettingsState>(
                builder: (context, state) {
                  if (state is SettingsLoading) {
                    return const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                      ),
                    );
                  } else if (state is SettingsLoaded) {
                    return RefreshIndicator(
                      onRefresh: () async {
                        await context.read<SettingsCubit>().loadUserProfile();
                      },
                      color: Colors.blue,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          ProfileSection(user: state.user),
                          const SizedBox(height: 16),
                          const PasswordSection(),
                          const SizedBox(height: 16),
                          PhoneSection(user: state.user),
                          const SizedBox(height: 16),
                          LocationSection(user: state.user),
                          const SizedBox(height: StitchSpace.lg),
                          ListTile(
                            shape: const RoundedRectangleBorder(
                              borderRadius: StitchRadius.md,
                            ),
                            tileColor:
                                palette[StitchColor.surfaceContainerLowest],
                            leading: Icon(
                              Icons.repeat_rounded,
                              color: palette[StitchColor.primary],
                            ),
                            title: Text(
                              'Recurring rides',
                              style: StitchText.titleMd.copyWith(
                                color: palette[StitchColor.onSurface],
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: palette[StitchColor.onSurfaceVariant],
                            ),
                            onTap: () =>
                                context.push(AppShellRoutes.subscriptions),
                          ),
                          const SizedBox(height: StitchSpace.md),
                          AppButton(
                            label: 'Log out',
                            secondary: true,
                            onPressed: () => context.read<HomeCubit>().logout(),
                          ),
                        ],
                      ),
                    );
                  } else if (state is SettingsError) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.red[50],
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.error_outline,
                              size: 48,
                              color: Colors.red[400],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Something went wrong',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[800],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            state.message,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: () =>
                                context.read<SettingsCubit>().loadUserProfile(),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Try Again'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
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
    );
  }
}
