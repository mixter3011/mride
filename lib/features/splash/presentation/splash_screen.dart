import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/themes/shad_theme.dart';
import '../../../shared/widgets/stitch_components.dart';
import '../../auth/presentation/components/auth_layout.dart';
import '../bloc/splash_bloc.dart';
import '../bloc/splash_event.dart';
import '../bloc/splash_state.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const _StartupView();
}

class _StartupView extends StatefulWidget {
  const _StartupView();

  @override
  State<_StartupView> createState() => _StartupViewState();
}

class _StartupViewState extends State<_StartupView> {
  @override
  void initState() {
    super.initState();
    context.read<SplashBloc>().add(AppStarted());
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<SplashBloc, SplashState>(
    listener: (context, state) {
      if (state is SplashAuthenticated) context.goNamed('home');
    },
    builder: (context, state) => switch (state) {
      SplashUnauthenticated() => const FacultyLanding(),
      SplashUnavailable() => AuthLayout(
        body: ErrorState(
          title: 'Could not restore your session',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onRetry: () => context.read<SplashBloc>().add(AppStarted()),
        ),
      ),
      _ => const Scaffold(
        body: Center(
          child: SkeletonBox(
            height: StitchSpace.touchTarget,
            width: StitchSpace.xxxl * 3,
            semanticLabel: 'Checking your session',
          ),
        ),
      ),
    },
  );
}

class FacultyLanding extends StatelessWidget {
  const FacultyLanding({super.key});

  void _openAuth(BuildContext context, String routeName) {
    final router = GoRouter.of(context);
    if (kDebugMode) {
      // Temporary physical-device diagnostics. These routes have no user data.
      debugPrint('MRIDE landing tap → ${router.namedLocation(routeName)}');
    }
    router.goNamed(routeName);
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final foreground = palette[StitchColor.onSurface];
    final muted = palette[StitchColor.onSurfaceVariant];
    return AuthLayout(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: StitchSpace.touchTarget,
                height: StitchSpace.touchTarget,
                decoration: BoxDecoration(
                  color: palette[StitchColor.primaryContainer],
                  borderRadius: StitchRadius.md,
                ),
                child: Icon(
                  Icons.directions_car_rounded,
                  color: palette[StitchColor.onPrimaryContainer],
                ),
              ),
              const SizedBox(width: StitchSpace.sm),
              Expanded(child: Text('MRIDE', style: StitchText.titleLg)),
              const Flexible(
                child: StatusChip(
                  label: 'MRIIRS Faculty',
                  tone: StatusTone.success,
                  icon: Icons.verified_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: StitchSpace.xxxl),
          ClipRRect(
            borderRadius: StitchRadius.xl,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.asset(
                'assets/images/faculty_commute.jpg',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          ),
          const SizedBox(height: StitchSpace.xl),
          Text.rich(
            TextSpan(
              text: 'Share your commute.\n',
              children: [
                TextSpan(
                  text: 'Split the cost.',
                  style: TextStyle(color: palette[StitchColor.primary]),
                ),
              ],
            ),
            style: StitchText.displayMobile.copyWith(color: foreground),
          ),
          const SizedBox(height: StitchSpace.xl),
          Text(
            'Verified carpooling exclusively for MRIIRS faculty and staff across Faridabad and Delhi NCR.',
            style: StitchText.bodyLg.copyWith(color: muted),
          ),
          const SizedBox(height: StitchSpace.xl),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TrustCard(
                  icon: Icons.badge_outlined,
                  label: 'Verified faculty email',
                ),
              ),
              SizedBox(width: StitchSpace.sm),
              Expanded(
                child: _TrustCard(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Chat with co-travellers',
                ),
              ),
            ],
          ),
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            label: 'Sign in with faculty email',
            onPressed: () => _openAuth(context, 'signIn'),
          ),
          const SizedBox(height: StitchSpace.md),
          AppButton(
            label: 'Create faculty account',
            secondary: true,
            onPressed: () => _openAuth(context, 'signUp'),
          ),
          const SizedBox(height: StitchSpace.md),
          Text(
            'MRIDE • MRIIRS Faculty Mobility • Faridabad',
            textAlign: TextAlign.center,
            style: StitchText.bodyMd.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

class _TrustCard extends StatelessWidget {
  const _TrustCard({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(StitchSpace.md),
      decoration: BoxDecoration(
        color:
            palette[palette.brightness == Brightness.light
                ? StitchColor.surfaceContainerLow
                : StitchColor.surfaceContainer],
        borderRadius: StitchRadius.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: StitchSpace.icon,
            color: palette[StitchColor.primary],
          ),
          const SizedBox(height: StitchSpace.xs),
          Text(label, style: StitchText.labelMd),
        ],
      ),
    );
  }
}
