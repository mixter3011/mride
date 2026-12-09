import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/themes/shad_theme.dart';
import '../../../shared/widgets/stitch_components.dart';
import 'bloc/auth_bloc.dart';
import 'bloc/auth_event.dart';
import 'bloc/auth_state.dart';
import 'components/auth_layout.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  static const _domain = String.fromEnvironment(
    'MRIDE_INSTITUTE_DOMAIN',
    defaultValue: 'mriu.edu.in',
  );
  // TODO(release): set the approved policy URLs in the app environment.
  static const _devTermsUrl = 'https://example.com/terms';
  static const _devPrivacyUrl = 'https://example.com/privacy';

  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  Timer? _retryTimer;
  bool _consent = false;
  bool _showPassword = false;
  bool _showConfirmation = false;

  @override
  void dispose() {
    _retryTimer?.cancel();
    for (final controller in [
      _first,
      _last,
      _email,
      _mobile,
      _password,
      _confirmation,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      (value?.trim().isEmpty ?? true) ? 'Required' : null;

  String? _phoneNumber(String? input) {
    final value = (input ?? '').replaceAll(RegExp(r'[\s()-]'), '');
    if (RegExp(r'^[0-9]{10}$').hasMatch(value)) return '+91$value';
    if (RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(value)) return value;
    return null;
  }

  void _submit() {
    if (!_consent || !(_form.currentState?.validate() ?? false)) return;
    final mobile = _phoneNumber(_mobile.text);
    if (mobile == null) return;
    context.read<AuthBloc>().add(
      SignUpRequested(
        fullName: '${_first.text.trim()} ${_last.text.trim()}',
        email: _email.text.trim(),
        phone: mobile,
        password: _password.text,
        confirmPassword: _confirmation.text,
      ),
    );
  }

  Future<void> _openPolicy(String name, String fallback) async {
    final value = dotenv.isInitialized ? dotenv.env[name] : null;
    final uri = Uri.tryParse(
      value?.trim().isNotEmpty == true ? value! : fallback,
    );
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
      } catch (_) {
        // Report unavailable policy links below.
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this policy.')),
      );
    }
  }

  void _onAuth(BuildContext context, AuthState state) {
    _retryTimer?.cancel();
    if (state is AuthEmailUnverified) {
      context.goNamed(
        'verifyOtp',
        extra: {'email': state.email, 'token': state.token},
      );
    } else if (state is AuthError && state.retryAt != null) {
      final remaining = state.retryAt!.difference(DateTime.now());
      if (remaining > Duration.zero) {
        _retryTimer = Timer(remaining, () {
          if (mounted) setState(() {});
        });
      }
    }
  }

  Widget _visibility(bool visible, VoidCallback toggle) => IconButton(
    tooltip: visible ? 'Hide password' : 'Show password',
    onPressed: toggle,
    icon: Icon(
      visible ? Icons.visibility_off_rounded : Icons.visibility_rounded,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final muted = StitchText.bodyMd.copyWith(
      color: palette[StitchColor.onSurfaceVariant],
    );
    const gap = SizedBox(height: StitchSpace.md);
    return BlocConsumer<AuthBloc, AuthState>(
      listener: _onAuth,
      builder: (context, state) {
        final busy = state is AuthLoading;
        final retryLocked =
            state is AuthError &&
            (state.retryAt?.isAfter(DateTime.now()) ?? false);
        return AuthLayout(
          body: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthBackBar(
                  onBack: () {
                    if (!busy) context.go('/');
                  },
                ),
                const SizedBox(height: StitchSpace.lg),
                Text('Create faculty account', style: StitchText.headlineLg),
                const SizedBox(height: StitchSpace.xs),
                Text(
                  'Verify your university email to join the MRIIRS carpooling network.',
                  style: muted,
                ),
                const SizedBox(height: StitchSpace.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppInput(
                        label: 'First name',
                        controller: _first,
                        validator: _required,
                      ),
                    ),
                    const SizedBox(width: StitchSpace.md),
                    Expanded(
                      child: AppInput(
                        label: 'Last name',
                        controller: _last,
                        validator: (value) {
                          if (_required(value) != null) return 'Required';
                          final name =
                              '${_first.text.trim()} ${_last.text.trim()}';
                          return name.runes.length > 100
                              ? 'Full name is too long.'
                              : null;
                        },
                      ),
                    ),
                  ],
                ),
                gap,
                AppInput(
                  label: 'Institute email',
                  hint: 'name@$_domain',
                  icon: Icons.mail_outline_rounded,
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    final email = (value ?? '').trim();
                    final parts = email.split('@');
                    return parts.length == 2 &&
                            parts.first.isNotEmpty &&
                            parts.last.toLowerCase() == _domain.toLowerCase() &&
                            !RegExp(r'\s').hasMatch(email)
                        ? null
                        : 'Enter your faculty email at $_domain.';
                  },
                ),
                const SizedBox(height: StitchSpace.xs),
                Text(
                  'We will send a 6-digit verification code to this address.',
                  style: muted,
                ),
                gap,
                AppInput(
                  label: 'Mobile number',
                  icon: Icons.phone_outlined,
                  controller: _mobile,
                  keyboardType: TextInputType.phone,
                  validator: (value) => _phoneNumber(value) == null
                      ? 'Enter a valid mobile number.'
                      : null,
                ),
                gap,
                AppInput(
                  label: 'Password',
                  icon: Icons.lock_outline_rounded,
                  controller: _password,
                  obscureText: !_showPassword,
                  trailing: _visibility(
                    _showPassword,
                    () => setState(() => _showPassword = !_showPassword),
                  ),
                  validator: (value) => (value?.runes.length ?? 0) < 8
                      ? 'Use at least 8 characters.'
                      : null,
                ),
                const SizedBox(height: StitchSpace.xs),
                Text('At least 8 characters', style: muted),
                gap,
                AppInput(
                  label: 'Confirm password',
                  icon: Icons.lock_outline_rounded,
                  controller: _confirmation,
                  obscureText: !_showConfirmation,
                  trailing: _visibility(
                    _showConfirmation,
                    () =>
                        setState(() => _showConfirmation = !_showConfirmation),
                  ),
                  validator: (value) => value == _password.text
                      ? null
                      : 'The passwords do not match.',
                ),
                gap,
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _consent,
                  onChanged: busy
                      ? null
                      : (value) => setState(() => _consent = value ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    'I agree to the Terms of Service and Privacy Policy.',
                    style: muted,
                  ),
                ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: () => _openPolicy('TERMS_URL', _devTermsUrl),
                      child: const Text('Terms of Service'),
                    ),
                    TextButton(
                      onPressed: () =>
                          _openPolicy('PRIVACY_URL', _devPrivacyUrl),
                      child: const Text('Privacy Policy'),
                    ),
                  ],
                ),
                if (state is AuthError)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      state.message,
                      style: StitchText.bodyMd.copyWith(
                        color: palette[StitchColor.error],
                      ),
                    ),
                  ),
                gap,
                if (busy)
                  const SkeletonBox(
                    height: StitchSpace.touchTarget,
                    semanticLabel: 'Creating account',
                  )
                else
                  AppButton(
                    label: 'Create account',
                    onPressed: _consent && !retryLocked ? _submit : null,
                  ),
              ],
            ),
          ),
          footer: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Already have an account?', style: muted),
              TextButton(
                onPressed: busy ? null : () => context.goNamed('signIn'),
                child: const Text('Sign in'),
              ),
            ],
          ),
        );
      },
    );
  }
}
