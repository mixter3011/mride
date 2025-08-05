import 'package:go_router/go_router.dart';
import 'package:mride/features/auth/presentation/otp_screen.dart';
import 'presentation/signin_screen.dart';
import 'presentation/signup_screen.dart';

final List<GoRoute> authRoutes = [
  GoRoute(
    path: '/sign-in',
    name: 'signIn',
    builder: (context, state) => const SigninScreen(),
  ),
  GoRoute(
    path: '/sign-up',
    name: 'signUp',
    builder: (context, state) => const SignUpScreen(),
  ),
  GoRoute(
    path: '/verify-otp',
    name: 'verifyOtp',
    builder: (context, state) {
      final args = state.extra as Map<String, dynamic>?;
      return OtpScreen(
        email: args?['email'] ?? '',
        token: args?['token'] ?? '',
      );
    },
  ),
];
