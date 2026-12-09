import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/features/auth/presentation/otp_screen.dart';
import 'presentation/account_recovery_screen.dart';
import 'presentation/bloc/account_recovery_cubit.dart';
import 'presentation/bloc/otp_cubit.dart';
import 'presentation/signin_screen.dart';
import 'presentation/signup_screen.dart';

final List<GoRoute> authRoutes = [
  GoRoute(
    path: '/sign-in',
    name: 'signIn',
    builder: (context, state) => const SigninScreen(),
  ),
  GoRoute(
    path: '/account-recovery',
    name: 'accountRecovery',
    builder: (context, state) => BlocProvider(
      create: (context) => AccountRecoveryCubit(),
      child: const AccountRecoveryScreen(),
    ),
  ),
  GoRoute(
    path: '/sign-up',
    name: 'signUp',
    builder: (context, state) => const SignUpScreen(),
  ),
  GoRoute(
    path: '/verify-otp',
    name: 'verifyOtp',
    redirect: (context, state) =>
        state.extra is String && (state.extra as String).isNotEmpty
        ? null
        : '/sign-in',
    builder: (context, state) => BlocProvider(
      create: (_) => OtpCubit(state.extra! as String)..sendCode(),
      child: const OtpScreen(),
    ),
  ),
];
