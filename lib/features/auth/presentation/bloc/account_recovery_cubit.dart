import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/dio_client.dart';

enum RecoveryStep { email, reset, complete }

class AccountRecoveryState {
  const AccountRecoveryState({
    this.step = RecoveryStep.email,
    this.email,
    this.busy = false,
    this.error,
    this.secondsRemaining = 0,
  });

  final RecoveryStep step;
  final String? email;
  final bool busy;
  final String? error;
  final int secondsRemaining;
}

class AccountRecoveryCubit extends Cubit<AccountRecoveryState> {
  AccountRecoveryCubit({Dio? client})
    : _client =
          client ??
          Dio(
            BaseOptions(
              baseUrl: DioClient.baseUrl,
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(seconds: 30),
              contentType: Headers.jsonContentType,
            ),
          ),
      _ownsClient = client == null,
      super(const AccountRecoveryState());

  static const instituteDomain = String.fromEnvironment(
    'MRIDE_INSTITUTE_DOMAIN',
    defaultValue: 'mriu.edu.in',
  );

  final Dio _client;
  final bool _ownsClient;
  final _cancelToken = CancelToken();
  Timer? _countdown;

  Future<void> requestCode(String input) async {
    if (state.step != RecoveryStep.email ||
        state.busy ||
        state.secondsRemaining > 0) {
      return;
    }
    final email = input.trim();
    final address = email.split('@');
    if (address.length != 2 ||
        address.first.isEmpty ||
        address.last.toLowerCase() != instituteDomain.toLowerCase() ||
        RegExp(r'\s').hasMatch(email)) {
      _showError('Enter your faculty email at $instituteDomain.');
      return;
    }

    await _submit(
      '/auth/recovery/request',
      {'email': email},
      AccountRecoveryState(step: RecoveryStep.reset, email: email),
    );
  }

  Future<void> resetPassword(
    String inputCode,
    String password,
    String confirmation,
  ) async {
    final email = state.email;
    if (state.step != RecoveryStep.reset ||
        email == null ||
        state.busy ||
        state.secondsRemaining > 0) {
      return;
    }
    final code = inputCode.trim();
    if (code.length != 6) {
      _showError('Enter the six characters from your email.');
      return;
    }
    if (password.runes.length < 8 || password.runes.length > 72) {
      _showError('Use 8 to 72 characters for your new password.');
      return;
    }
    if (password != confirmation) {
      _showError('The passwords do not match.');
      return;
    }

    await _submit(
      '/auth/recovery/confirm',
      {
        'email': email,
        'code': code,
        'password': password,
        'confirm_password': confirmation,
      },
      const AccountRecoveryState(step: RecoveryStep.complete),
    );
  }

  void restart() {
    if (state.busy || state.secondsRemaining > 0) return;
    emit(const AccountRecoveryState());
  }

  Future<void> _submit(
    String path,
    Map<String, String> data,
    AccountRecoveryState next,
  ) async {
    final step = state.step;
    final email = state.email;
    emit(AccountRecoveryState(step: step, email: email, busy: true));

    try {
      await _client.post<void>(path, data: data, cancelToken: _cancelToken);
      if (!isClosed) emit(next);
    } on DioException catch (error) {
      if (isClosed) return;
      final message = switch (error.response?.statusCode) {
        400 when step == RecoveryStep.reset =>
          'Check the code and password. If the code expired, request a new one.',
        400 => 'Check your faculty email address and try again.',
        403 => 'Use an eligible faculty email address.',
        413 => 'This request is too large. Check your entries.',
        429 => 'Too many requests. Try again shortly.',
        null => 'Could not connect. Check your connection and try again.',
        _ => 'Could not complete password recovery. Try again.',
      };
      final retry = error.response?.statusCode == 429
          ? int.tryParse(error.response?.headers.value('retry-after') ?? '')
          : null;
      _showError(
        message,
        secondsRemaining: retry != null && retry > 0 ? retry : 0,
      );
    }
  }

  void _showError(String message, {int secondsRemaining = 0}) {
    emit(
      AccountRecoveryState(
        step: state.step,
        email: state.email,
        error: message,
        secondsRemaining: secondsRemaining,
      ),
    );
    if (secondsRemaining == 0) return;

    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = secondsRemaining - timer.tick;
      if (remaining <= 0) timer.cancel();
      emit(
        AccountRecoveryState(
          step: state.step,
          email: state.email,
          error: state.error,
          secondsRemaining: remaining > 0 ? remaining : 0,
        ),
      );
    });
  }

  @override
  Future<void> close() {
    _countdown?.cancel();
    _cancelToken.cancel();
    if (_ownsClient) _client.close(force: true);
    return super.close();
  }
}
