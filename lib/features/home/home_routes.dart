import 'package:go_router/go_router.dart';
import 'package:mride/features/home/presentation/home_screen.dart';

final homeRoutes = <GoRoute>[
  GoRoute(
    path: '/home',
    name: 'home',
    builder: (context, state) => const HomeScreen(),
  ),
];
