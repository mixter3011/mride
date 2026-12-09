import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/themes/shad_theme.dart';
import '../../../shared/widgets/stitch_components.dart';
import 'bloc/account_recovery_cubit.dart';

class AccountRecoveryScreen extends StatefulWidget {
  const AccountRecoveryScreen({super.key});

  @override
  State<AccountRecoveryScreen> createState() => _AccountRecoveryScreenState();
}

class _AccountRecoveryScreenState extends State<AccountRecoveryScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _backToSignIn() => context.goNamed('signIn');

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final cubit = context.read<AccountRecoveryCubit>();

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _backToSignIn),
        title: Text('Account recovery', style: StitchText.titleMd),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(StitchSpace.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: StitchSpace.authFormWidth,
              ),
              child: BlocConsumer<AccountRecoveryCubit, AccountRecoveryState>(
                listenWhen: (previous, current) =>
                    previous.step != current.step,
                listener: (context, state) {
                  _code.clear();
                  _password.clear();
                  _confirmation.clear();
                },
                builder: (context, state) {
                  final isReset = state.step == RecoveryStep.reset;
                  final isComplete = state.step == RecoveryStep.complete;
                  final canSubmit = !state.busy && state.secondsRemaining == 0;
                  final (title, subtitle) = switch (state.step) {
                    RecoveryStep.email => (
                      'Forgot password?',
                      'Enter your MRIIRS faculty email to request a reset code.',
                    ),
                    RecoveryStep.reset => (
                      'Set new password',
                      'If your account is eligible, a code was sent to ${state.email}.',
                    ),
                    RecoveryStep.complete => (
                      'Password updated',
                      'Sign in with your new password.',
                    ),
                  };

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!isComplete)
                        Text(
                          isReset
                              ? 'Step 2 of 2 · Reset password'
                              : 'Step 1 of 2 · Request a code',
                          style: StitchText.labelMd.copyWith(
                            color: palette[StitchColor.primary],
                          ),
                        ),
                      const SizedBox(height: StitchSpace.sm),
                      Text(title, style: StitchText.headlineLg),
                      const SizedBox(height: StitchSpace.xs),
                      Text(
                        subtitle,
                        style: StitchText.bodyMd.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                      const SizedBox(height: StitchSpace.xl),
                      if (isReset) ...[
                        AppInput(
                          label: 'Verification code',
                          icon: Icons.pin_rounded,
                          controller: _code,
                        ),
                        const SizedBox(height: StitchSpace.md),
                        AppInput(
                          label: 'New password',
                          icon: Icons.lock_rounded,
                          controller: _password,
                          obscureText: true,
                        ),
                        const SizedBox(height: StitchSpace.md),
                        AppInput(
                          label: 'Confirm new password',
                          icon: Icons.lock_rounded,
                          controller: _confirmation,
                          obscureText: true,
                        ),
                      ] else if (!isComplete)
                        AppInput(
                          label:
                              'Institute email · name@${AccountRecoveryCubit.instituteDomain}',
                          icon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                          controller: _email,
                        ),
                      if (state.error case final error?) ...[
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
                      const SizedBox(height: StitchSpace.lg),
                      if (isComplete)
                        AppButton(
                          label: 'Back to sign in',
                          onPressed: _backToSignIn,
                        )
                      else ...[
                        if (state.busy)
                          const SkeletonBox(
                            height: StitchSpace.touchTarget,
                            semanticLabel: 'Submitting request',
                          )
                        else
                          AppButton(
                            label: state.secondsRemaining > 0
                                ? 'Try again in ${state.secondsRemaining}s'
                                : isReset
                                ? 'Update password'
                                : 'Send reset code',
                            onPressed: canSubmit
                                ? () {
                                    FocusScope.of(context).unfocus();
                                    if (isReset) {
                                      cubit.resetPassword(
                                        _code.text,
                                        _password.text,
                                        _confirmation.text,
                                      );
                                    } else {
                                      cubit.requestCode(_email.text);
                                    }
                                  }
                                : null,
                          ),
                        const SizedBox(height: StitchSpace.sm),
                        AppButton(
                          label: isReset
                              ? 'Request a new code'
                              : 'Back to sign in',
                          onPressed: isReset
                              ? (canSubmit ? cubit.restart : null)
                              : _backToSignIn,
                          secondary: true,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
