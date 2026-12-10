import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:mride/features/settings/presentation/profile_screen.dart';
import 'package:mride/features/settings/presentation/settings_screen.dart';
import 'package:mride/injection.dart';

final settingsRoutes = <GoRoute>[
  GoRoute(
    path: '/profile',
    name: 'profile',
    builder: (context, state) => BlocProvider(
      create: (_) => getIt<SettingsCubit>()..loadUserProfile(),
      child: const ProfileScreen(),
    ),
  ),
  GoRoute(
    path: '/settings',
    name: 'settings',
    builder: (context, state) => BlocProvider(
      create: (_) => getIt<SettingsCubit>()..loadUserProfile(),
      child: const SettingsScreen(),
    ),
  ),
];
