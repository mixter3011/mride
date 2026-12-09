import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/features/home/presentation/home_screen.dart';
import 'package:mride/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:mride/injection.dart';

import '../notifications/presentation/notification_screen.dart';

final homeRoutes = <GoRoute>[
  GoRoute(
    path: '/home',
    name: 'home',
    builder: (context, state) => MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) {
            final homeCubit = getIt<HomeCubit>();
            homeCubit.loadUserProfile();
            return homeCubit;
          },
        ),
        BlocProvider(create: (context) => ToggleCubit()),
      ],
      child: const HomeScreen(),
    ),
  ),
  GoRoute(
    path: '/notifications',
    name: 'notifications',
    builder: (context, state) {
      final homeCubit = getIt<HomeCubit>();
      if (homeCubit.state is! HomeLoaded) {
        homeCubit.loadUserProfile();
      }

      return MultiBlocProvider(
        providers: [
          BlocProvider.value(value: homeCubit),
          BlocProvider(create: (context) => getIt<NotificationsCubit>()),
        ],
        child: const NotificationsScreen(),
      );
    },
  ),
];
