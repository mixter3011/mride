import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/home_screen.dart';
import 'package:mride/injection.dart';

final homeRoutes = <GoRoute>[
  GoRoute(
    path: '/home',
    name: 'home',
    builder: (context, state) => BlocProvider(
      create: (context) => HomeCubit(getIt()),
      child: const HomeScreen(),
    ),
  ),
];
