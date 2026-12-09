import 'package:flutter/material.dart';
import 'components/phone_component.dart';
import 'package:go_router/go_router.dart';
import 'components/profile_component.dart';
import 'components/location_component.dart';
import 'components/password_component.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/components/sidebar.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    BlocProvider.of<SettingsCubit>(context).loadUserProfile();
  }

  void _handleMenuItemTap(String menuItem) {
    switch (menuItem) {
      case 'Home':
        Navigator.pop(context);
        context.go('/home');
        break;
      case 'History':
        Navigator.pop(context);
        context.go('/history');
        break;
      case 'Inbox':
        Navigator.pop(context);
        context.go('/notifications');
        break;
      case 'Settings':
        Navigator.pop(context);
        break;
      case 'Subscriptions':
        context.go('/subscriptions');
        break;
      case 'Chat':
        Navigator.pop(context);
        context.go('/chat');
        break;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          if (state is HomeLoaded) {
            return CustomSidebar(
              userName: state.user.name,
              userEmail: state.user.email,
              onLogout: () {
                Navigator.pop(context);
                BlocProvider.of<HomeCubit>(context).logout();
              },
              onMenuItemTap: _handleMenuItemTap,
            );
          }
          return CustomSidebar(
            userName: 'Loading...',
            userEmail: 'loading@example.com',
            onLogout: () {
              Navigator.pop(context);
              context.go('/');
            },
            onMenuItemTap: _handleMenuItemTap,
          );
        },
      ),
      backgroundColor: const Color(0xFFF8F9FA),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF2A2A4E), Color(0xFF1A1A2E)],
              ),
            ),
          ),
          Container(
            decoration: const BoxDecoration(color: Color(0xFFF8F9FA)),
            child: Column(
              children: [
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: IconButton(
                            onPressed: () =>
                                _scaffoldKey.currentState?.openDrawer(),
                            icon: const Icon(
                              Icons.menu,
                              color: Colors.black,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        const Text(
                          'Settings',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 20,
                            color: Colors.black,
                          ),
                        ),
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
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.blue,
                            ),
                          ),
                        );
                      } else if (state is SettingsLoaded) {
                        return RefreshIndicator(
                          onRefresh: () async {
                            await context
                                .read<SettingsCubit>()
                                .loadUserProfile();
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
                                onPressed: () => context
                                    .read<SettingsCubit>()
                                    .loadUserProfile(),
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
        ],
      ),
    );
  }
}
