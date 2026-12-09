import 'package:mride/injection.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';

import 'presentation/bloc/subscription_cubit.dart';
import 'presentation/bloc/subscription_toggle_cubit.dart';
import 'presentation/subscription_screen.dart';

final subscriptionsRoutes = <GoRoute>[
  GoRoute(
    path: '/subscriptions',
    name: 'subscriptions',
    builder: (context, state) => MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => getIt<SubscriptionCubit>()),
        BlocProvider(create: (context) => getIt<SubscriptionToggleCubit>()),
        BlocProvider(
          create: (context) {
            final homeCubit = getIt<HomeCubit>();
            homeCubit.loadUserProfile();
            return homeCubit;
          },
        ),
      ],
      child: const SubscriptionScreen(),
    ),
  ),
];
