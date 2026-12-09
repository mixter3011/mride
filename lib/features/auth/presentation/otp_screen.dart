import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/websocket.dart';
import '../../../shared/themes/shad_theme.dart';
import '../../../shared/widgets/stitch_components.dart';
import 'bloc/otp_cubit.dart';
import 'components/auth_layout.dart';
import 'components/auth_location.dart';
import 'components/otp_input.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  String _code = '';

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OtpCubit>();
    final palette = StitchPalette.of(context);
    final muted = StitchText.bodyMd.copyWith(
      color: palette[StitchColor.onSurfaceVariant],
    );

    return BlocConsumer<OtpCubit, OtpState>(
      listener: (context, state) async {
        if (!state.verified) return;
        final socket = WebSocketService()..enableReconnection();
        unawaited(socket.connect());
        await offerPickupLocation(context);
        if (context.mounted) context.goNamed('home');
      },
      builder: (context, state) {
        final ready = !state.busy && state.retrySeconds == 0;
        final minutes = (state.retrySeconds ~/ 60).toString().padLeft(2, '0');
        final seconds = (state.retrySeconds % 60).toString().padLeft(2, '0');
        return AuthLayout(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthBackBar(
                title: 'Verification',
                onBack: () => context.goNamed('signIn'),
              ),
              const SizedBox(height: StitchSpace.xl),
              Text('Enter 6-digit code', style: StitchText.headlineLg),
              const SizedBox(height: StitchSpace.xs),
              Text(
                '${state.sent ? "Sent to" : "Send a code to"} ${cubit.email}',
                style: muted,
              ),
              const SizedBox(height: StitchSpace.xl),
              OtpInputComponent(
                enabled: !state.busy,
                onChanged: (value) => setState(() => _code = value),
              ),
              if (state.error case final error?) ...[
                const SizedBox(height: StitchSpace.md),
                Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: palette[StitchColor.error],
                      ),
                      const SizedBox(width: StitchSpace.sm),
                      Expanded(
                        child: Text(
                          error,
                          style: StitchText.bodyMd.copyWith(
                            color: palette[StitchColor.error],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: StitchSpace.xl),
              if (state.busy)
                const SkeletonBox(
                  height: StitchSpace.touchTarget,
                  semanticLabel: 'Working',
                )
              else
                AppButton(
                  label: 'Verify email',
                  onPressed: ready && _code.length == 6
                      ? () => cubit.verify(_code)
                      : null,
                ),
              const SizedBox(height: StitchSpace.sm),
              TextButton(
                onPressed: ready ? cubit.sendCode : null,
                child: Text(
                  state.retrySeconds > 0
                      ? 'Resend code in $minutes:$seconds'
                      : state.sent
                      ? 'Resend code'
                      : 'Send code',
                ),
              ),
            ],
          ),
          footer: TextButton(
            onPressed: state.busy ? null : () => context.goNamed('signUp'),
            child: const Text('Change email address'),
          ),
        );
      },
    );
  }
}
