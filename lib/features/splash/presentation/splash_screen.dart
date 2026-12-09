import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

import '../bloc/splash_bloc.dart';
import '../bloc/splash_event.dart';
import '../bloc/splash_state.dart';
import 'package:mride/shared/themes/app_colors.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  bool _showContent = false;
  bool _isCheckingAuth = true;
  bool _isUnavailable = false;
  late final StreamSubscription<SplashState> _startup;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    final bloc = context.read<SplashBloc>();
    _startup = bloc.stream.listen(_onStartup);
    bloc.add(AppStarted());
  }

  @override
  void dispose() {
    unawaited(_startup.cancel());
    _fadeController.dispose();
    super.dispose();
  }

  void _onStartup(SplashState state) {
    if (!mounted) return;
    if (state is SplashAuthenticated) {
      context.goNamed('home');
      return;
    }
    setState(() {
      _isCheckingAuth = state is SplashInitial;
      _isUnavailable = state is SplashUnavailable;
      _showContent = state is SplashUnauthenticated;
    });
    if (_showContent) _fadeController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final shad = ShadTheme.of(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: shad.colorScheme.background,
      body: SafeArea(
        child: _isCheckingAuth
            ? Center(
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: Lottie.asset(
                    'assets/lottie/splash.json',
                    fit: BoxFit.cover,
                  ),
                ),
              )
            : _isUnavailable
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(StitchSpace.lg),
                  child: ErrorState(
                    title: 'Could not restore your session',
                    message: 'Check your connection and try again.',
                    actionLabel: 'Try again',
                    onRetry: () => context.read<SplashBloc>().add(AppStarted()),
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Column(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: screenWidth * 0.8,
                            height: screenWidth * 0.8,
                            child: Lottie.asset(
                              'assets/lottie/splash.json',
                              fit: BoxFit.contain,
                            ),
                          ),
                          Positioned(
                            bottom: screenWidth * 0.1,
                            child: Text(
                              'MRIDE',
                              style: shad.textTheme.h1Large.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_showContent)
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: SizedBox(
                          height: screenHeight * 0.25,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Share the Journey',
                                style: shad.textTheme.h1.copyWith(),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Split the Cost',
                                style: shad.textTheme.h1.copyWith(
                                  color: AppColors.blue600,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Text(
                                  'Connect with fellow travelers, reduce your carbon footprint, and save money on your commute.',
                                  style: shad.textTheme.p.copyWith(height: 1.4),
                                  textAlign: TextAlign.center,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    if (_showContent)
                      Expanded(
                        flex: 2,
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ShadButton(
                                leading: const Icon(
                                  LucideIcons.logIn,
                                  size: 22,
                                ),
                                width: 200,
                                child: const Text(
                                  'SIGN IN',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onPressed: () => context.goNamed('signIn'),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Don\'t have an account?',
                                style: shad.textTheme.small.copyWith(
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ShadButton.outline(
                                leading: const Icon(
                                  LucideIcons.userPlus,
                                  size: 20,
                                ),
                                width: 200,
                                child: const Text(
                                  'SIGN UP',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onPressed: () => context.goNamed('signUp'),
                              ),
                            ],
                          ),
                        ),
                      ),

                    if (_showContent)
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 30),
                          child: Text(
                            'Making transportation affordable, sustainable & social.\nMade & © by Sabysasachi.',
                            style: shad.textTheme.small.copyWith(
                              color: shad.colorScheme.mutedForeground,
                              fontSize: 12,
                              height: 1.4,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
