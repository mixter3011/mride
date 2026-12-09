import 'package:mride/injection.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/settings/presentation/settings_screen.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';

final settingsRoutes = <GoRoute>[
  GoRoute(
    path: '/settings',
    name: 'settings',
    builder: (context, state) {
      final homeCubit = getIt<HomeCubit>();
      if (homeCubit.state is! HomeLoaded) {
        homeCubit.loadUserProfile();
      }

      return MultiBlocProvider(
        providers: [
          BlocProvider.value(value: homeCubit),
          BlocProvider(create: (context) => getIt<SettingsCubit>()),
        ],
        child: const SettingsScreen(),
      );
    },
  ),
];
