import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/themes/shad_theme.dart';
import '../../../shared/widgets/stitch_components.dart';
import 'bloc/auth_bloc.dart';
import 'bloc/auth_event.dart';
import 'bloc/auth_state.dart';
import 'components/auth_layout.dart';

class SigninScreen extends StatefulWidget {
  const SigninScreen({super.key});

  @override
  State<SigninScreen> createState() => _SigninScreenState();
}

class _SigninScreenState extends State<SigninScreen> {
  static const _domain = String.fromEnvironment(
    'MRIDE_INSTITUTE_DOMAIN',
    defaultValue: 'mriu.edu.in',
  );

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _preparing = false;
  Timer? _retryTimer;
  String? _localError;

  Future<Position> _location() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Location services are disabled');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('Location access is unavailable');
    }
    return Geolocator.getCurrentPosition();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_preparing || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _preparing = true;
      _localError = null;
    });
    try {
      final device = DeviceInfoPlugin();
      final id = Platform.isAndroid
          ? (await device.androidInfo).id
          : Platform.isIOS
          ? (await device.iosInfo).identifierForVendor
          : null;
      if (!mounted) return;
      context.read<AuthBloc>().add(
        SignInRequested(
          email: _email.text.trim(),
          password: _password.text,
          getCurrentLocation: _location,
          deviceId: id ?? 'unknown_device',
          platform: Platform.operatingSystem,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _localError = 'Could not start sign-in. Try again.');
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    final parts = email.split('@');
    if (parts.length != 2 ||
        parts.first.isEmpty ||
        parts.last.toLowerCase() != _domain.toLowerCase() ||
        RegExp(r'\s').hasMatch(email)) {
      return 'Enter your faculty email at $_domain.';
    }
    return null;
  }

  void _onAuthState(BuildContext context, AuthState state) {
    _retryTimer?.cancel();
    if (state is AuthAuthenticated) {
      context.goNamed('home');
      return;
    }
    if (state is AuthError && state.retryAt != null) {
      final remaining = state.retryAt!.difference(DateTime.now());
      if (remaining > Duration.zero) {
        _retryTimer = Timer(remaining, () {
          if (mounted) setState(() {});
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final bodyColor = palette[StitchColor.onSurfaceVariant];
    return BlocConsumer<AuthBloc, AuthState>(
      listener: _onAuthState,
      builder: (context, state) {
        final busy = _preparing || state is AuthLoading;
        final retryLocked =
            state is AuthError &&
            (state.retryAt?.isAfter(DateTime.now()) ?? false);
        final error =
            _localError ?? (state is AuthError ? state.message : null);
        return AuthLayout(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthBackBar(onBack: () => context.go('/')),
              const SizedBox(height: StitchSpace.xl),
              Text('Welcome back', style: StitchText.headlineLg),
              const SizedBox(height: StitchSpace.xs),
              Text(
                'Sign in with your verified MRIIRS faculty email and password.',
                style: StitchText.bodyMd.copyWith(color: bodyColor),
              ),
              const SizedBox(height: StitchSpace.xl),
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppInput(
                      label: 'Faculty email',
                      hint: 'name@$_domain',
                      icon: Icons.mail_outline_rounded,
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      validator: _validateEmail,
                    ),
                    const SizedBox(height: StitchSpace.sm),
                    AppInput(
                      label: 'Password',
                      icon: Icons.lock_outline_rounded,
                      controller: _password,
                      obscureText: !_showPassword,
                      validator: (value) => value?.isNotEmpty ?? false
                          ? null
                          : 'Password is required',
                      labelAction: TextButton(
                        onPressed: busy
                            ? null
                            : () => context.pushNamed('accountRecovery'),
                        child: Text(
                          'Forgot password?',
                          style: StitchText.labelMd,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: _showPassword
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: StitchSpace.md),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: StitchText.bodyMd.copyWith(
                            color: palette[StitchColor.error],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: StitchSpace.xl),
                    if (busy)
                      const SkeletonBox(
                        height: StitchSpace.touchTarget,
                        semanticLabel: 'Signing in',
                      )
                    else
                      AppButton(
                        label: 'Sign in',
                        onPressed: retryLocked ? null : _submit,
                      ),
                  ],
                ),
              ),
            ],
          ),
          footer: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'New to MRIDE?',
                style: StitchText.bodyMd.copyWith(color: bodyColor),
              ),
              TextButton(
                onPressed: busy ? null : () => context.pushNamed('signUp'),
                child: Text(
                  'Verify faculty account',
                  style: StitchText.labelLg,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
