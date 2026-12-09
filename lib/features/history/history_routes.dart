import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/history/presentation/bloc/history_cubit.dart';
import 'package:mride/features/history/presentation/bloc/history_toggle_cubit.dart';
import 'package:mride/features/history/presentation/history_screen.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/injection.dart';

final historyRoutes = <GoRoute>[
  GoRoute(
    path: '/history',
    name: 'history',
    builder: (context, state) => MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => getIt<HistoryCubit>()),
        BlocProvider(create: (context) => getIt<HistoryToggleCubit>()),
        BlocProvider(
          create: (context) {
            final homeCubit = getIt<HomeCubit>();
            homeCubit.loadUserProfile();
            return homeCubit;
          },
        ),
      ],
      child: const HistoryScreen(),
    ),
  ),
];
