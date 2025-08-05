import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:mride/core/network/dio_client.dart';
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

    _initializeApp();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    await Future.delayed(const Duration(milliseconds: 2000));

    final isLoggedIn = await DioClient().isAuthenticated();

    if (!mounted) return;

    if (isLoggedIn) {
      context.goNamed('home');
    } else {
      setState(() {
        _isCheckingAuth = false;
        _showContent = true;
      });
      _fadeController.forward();
    }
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
