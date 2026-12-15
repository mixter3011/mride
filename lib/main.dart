import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mride/shared/navigation/notification_badge_cubit.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/themes/theme_cubit.dart';
import 'package:mride/shared/widgets/app_keyboard_behavior.dart';
import 'package:mride/injection.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'firebase_options.dart';

import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/splash/bloc/splash_bloc.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'core/network/dio_client.dart';

const _googleIosClientId =
    '935687460774-hs3hn8jsqhio2lvkr2hrbfm40m6lj5u3.apps.googleusercontent.com';
const _googleWebClientId =
    '935687460774-14lbcq9bjmfpje0r3qenvmk19khqjlu8.apps.googleusercontent.com';

Future<void> _initGoogleSignIn() async {
  try {
    await GoogleSignIn.instance.initialize(
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? _googleIosClientId
          : null,
      serverClientId: _googleWebClientId,
      hostedDomain: 'mriu.edu.in',
    );
  } catch (e) {
    debugPrint('Google Sign-In init failed: $e');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");

  // Firebase (mridefront) is used for push notifications only.
  // Guarded so it is safe even if another part of the app also initialises it.
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  await setupDependencies();
  await _initGoogleSignIn();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final ThemeCubit _themeCubit;
  late final RealtimeService _realtime;
  late final StreamSubscription<bool> _sessionSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeCubit = getIt.isRegistered<ThemeCubit>()
        ? getIt<ThemeCubit>()
        : ThemeCubit();
    _realtime = getIt<RealtimeService>();
    _sessionSubscription = DioClient().authStateStream.listen((authenticated) {
      if (!mounted || authenticated) return;
      _realtime.stop();
      getIt<NotificationBadgeCubit>().clear();
      AppRouter.router.goNamed('signIn');
    });
    _realtime.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_sessionSubscription.cancel());
    _realtime.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) _realtime.resume();
    if (state == AppLifecycleState.detached) _realtime.stop();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>.value(value: _themeCubit),
        BlocProvider(create: (_) => SplashBloc()),
        BlocProvider(create: (_) => AuthBloc()),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) => ShadApp.router(
          themeMode: themeMode,
          theme: lightShadTheme,
          darkTheme: darkShadTheme,
          routerConfig: AppRouter.router,
          debugShowCheckedModeBanner: false,
          builder: (context, child) =>
              AppKeyboardBehavior(child: ScaffoldMessenger(child: child!)),
        ),
      ),
    );
  }
}
