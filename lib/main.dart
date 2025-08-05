import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/splash/bloc/splash_bloc.dart';
import 'features/splash/bloc/splash_event.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DioClient().init();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final ThemeMode _themeMode = ThemeMode.light;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SplashBloc()..add(AppStarted())),
        BlocProvider(create: (_) => AuthBloc()),
      ],
      child: ShadApp.router(
        themeMode: _themeMode,
        theme: lightShadTheme,
        darkTheme: darkShadTheme,
        routerConfig: AppRouter.router,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => ScaffoldMessenger(child: child!),
      ),
    );
  }
}
