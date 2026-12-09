import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/dio_client.dart';

class OtpState {
  const OtpState({
    this.busy = false,
    this.sent = false,
    this.verified = false,
    this.retrySeconds = 0,
    this.error,
  });

  final bool busy;
  final bool sent;
  final bool verified;
  final int retrySeconds;
  final String? error;
}

class OtpCubit extends Cubit<OtpState> {
  OtpCubit(this.email, {DioClient? client})
    : _client = client ?? DioClient(),
      super(const OtpState());

  final String email;
  final DioClient _client;
  Timer? _countdown;

  Future<void> sendCode() => _run();

  Future<void> verify(String code) async {
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) return;
    await _run(code: code);
  }

  Future<void> _run({String? code}) async {
    if (state.busy || state.verified || state.retrySeconds > 0) return;
    final sent = state.sent;
    emit(OtpState(busy: true, sent: sent));
    try {
      final response = await _client.post<void>(
        code == null ? '/auth/send-email-otp' : '/auth/verify-email-otp',
        data: {'email': email, if (code != null) 'code': code},
      );
      if (!isClosed) {
        _show(
          OtpState(
            sent: true,
            verified: code != null,
            retrySeconds: code == null
                ? (int.tryParse(response.headers.value('retry-after') ?? '') ??
                      0)
                : 0,
          ),
        );
      }
    } on ApiException catch (error) {
      if (isClosed) return;
      if (error.statusCode == 401) {
        await _client.clearTokens();
        if (isClosed) return;
      }
      final message = switch (error) {
        NetworkException() =>
          'Could not connect. Check your connection and try again.',
        ApiException(statusCode: 400) when code != null =>
          'That code did not work. Check the latest email or request a new code.',
        ApiException(statusCode: 429) =>
          'Too many attempts. Try again after the countdown.',
        ApiException(statusCode: 403) =>
          'Use an eligible MRIIRS faculty email.',
        ApiException(statusCode: 401) => 'Your session ended. Sign in again.',
        _ =>
          code == null
              ? 'Could not send the code. Try again.'
              : 'Could not verify the code. Try again.',
      };
      final retry = error.retryAfterSeconds;
      _show(
        OtpState(
          sent: sent,
          error: message,
          // The resend-specific 429 may omit Retry-After. Back off locally in that case.
          retrySeconds: error.statusCode == 429
              ? (retry != null && retry > 0 ? retry : 30)
              : 0,
        ),
      );
    }
  }

  void _show(OtpState status) {
    emit(status);
    _countdown?.cancel();
    if (status.retrySeconds <= 0) return;
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = status.retrySeconds - timer.tick;
      if (remaining <= 0) timer.cancel();
      emit(
        OtpState(
          sent: status.sent,
          error: status.error,
          retrySeconds: remaining > 0 ? remaining : 0,
        ),
      );
    });
  }

  @override
  Future<void> close() {
    _countdown?.cancel();
    return super.close();
  }
}
