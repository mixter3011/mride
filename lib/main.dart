import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/themes/theme_cubit.dart';
import 'package:mride/shared/widgets/app_keyboard_behavior.dart';
import 'package:mride/injection.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'firebase_options.dart';

import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/splash/bloc/splash_bloc.dart';
import 'features/splash/bloc/splash_state.dart';
import 'core/services/websocket.dart';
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
  late final WebSocketService _webSocketService;
  late final StreamSubscription<bool> _sessionSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeCubit = getIt.isRegistered<ThemeCubit>()
        ? getIt<ThemeCubit>()
        : ThemeCubit();
    _webSocketService = WebSocketService();
    _sessionSubscription = DioClient().authStateStream.listen((authenticated) {
      if (!mounted || authenticated) return;
      _webSocketService.disableReconnection();
      _webSocketService.disconnect();
      AppRouter.router.goNamed('signIn');
    });
    _webSocketService.disableReconnection();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_sessionSubscription.cancel());
    _webSocketService.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.resumed:
        debugPrint('📱 App resumed');
        _webSocketService.reconnectIfNeeded();
        break;
      case AppLifecycleState.paused:
        debugPrint('⏸️ App paused');

        break;
      case AppLifecycleState.inactive:
        debugPrint('💤 App inactive');
        break;
      case AppLifecycleState.detached:
        debugPrint('🔌 App detached');
        _webSocketService.disconnect();
        break;
      case AppLifecycleState.hidden:
        debugPrint('👻 App hidden');
        break;
    }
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
          builder: (context, child) => BlocListener<SplashBloc, SplashState>(
            listener: (context, state) {
              if (state is SplashAuthenticated) {
                _webSocketService.enableReconnection();
                unawaited(_webSocketService.connect());
              }
            },
            child: AppKeyboardBehavior(child: ScaffoldMessenger(child: child!)),
          ),
        ),
      ),
    );
  }
}
