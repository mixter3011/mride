import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/websocket.dart';
import 'auth_event.dart';
import 'auth_state.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../../../core/network/dio_client.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepositoryImpl repository;
  final WebSocketService _webSocketService = WebSocketService();

  AuthBloc()
    : repository = AuthRepositoryImpl(AuthRemoteDataSourceImpl(DioClient())),
      super(const AuthInitial()) {
    on<SignInRequested>(_onSignInRequested);
    on<SignUpRequested>(_onSignUpRequested);
    on<LoggedOut>(_onLoggedOut);
    on<CheckAuthStatus>(_onCheckAuthStatus);
  }

  Future<void> _onSignInRequested(
    SignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is AuthLoading ||
        (current is AuthError &&
            (current.retryAt?.isAfter(DateTime.now()) ?? false))) {
      return;
    }
    emit(const AuthLoading());

    try {
      final user = await repository.signIn(
        email: event.email,
        password: event.password,
      );

      final position = await event.getCurrentLocation();

      await repository.updateLocation(position.latitude, position.longitude);

      await repository.fetchNearbyRides(
        fromLat: position.latitude,
        fromLng: position.longitude,
        toLat: position.latitude,
        toLng: position.longitude,
      );

      _webSocketService.enableReconnection();
      await Future.delayed(const Duration(milliseconds: 300));
      await _webSocketService.connect();

      emit(AuthAuthenticated(user: user));
    } on ApiException catch (error) {
      final seconds = error.retryAfterSeconds ?? 0;
      final message = switch (error) {
        NetworkException() =>
          'Could not connect. Check your connection and try again.',
        ApiException(statusCode: 401) =>
          'That email and password did not match.',
        ApiException(statusCode: 403) =>
          'Use an eligible MRIIRS faculty email.',
        ApiException(statusCode: 429) =>
          'Too many attempts. Try again shortly.',
        _ => 'Could not sign in. Please try again.',
      };
      emit(
        AuthError(
          message: message,
          retryAt: error.statusCode == 429 && seconds > 0
              ? DateTime.now().add(Duration(seconds: seconds))
              : null,
        ),
      );
    } catch (_) {
      emit(const AuthError(message: 'Could not sign in. Please try again.'));
    }
  }

  Future<void> _onSignUpRequested(
    SignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is AuthLoading ||
        (current is AuthError &&
            (current.retryAt?.isAfter(DateTime.now()) ?? false))) {
      return;
    }
    emit(const AuthLoading());

    try {
      await repository.signUp(
        fullName: event.fullName,
        email: event.email,
        password: event.password,
        confirmPassword: event.confirmPassword,
        phone: event.phone,
      );
      final token = await DioClient().getToken();
      if (token == null) throw StateError('Signup session missing');
      emit(AuthEmailUnverified(email: event.email, token: token));
    } on ApiException catch (error) {
      final seconds = error.retryAfterSeconds ?? 0;
      final message = switch (error) {
        NetworkException() =>
          'Could not connect. Check your connection and try again.',
        ApiException(statusCode: 400) =>
          'Check your details. If you already registered, sign in.',
        ApiException(statusCode: 403) =>
          'Use an eligible MRIIRS faculty email.',
        ApiException(statusCode: 429) =>
          'Too many attempts. Try again shortly.',
        _ => 'Could not create your account. Try again.',
      };
      emit(
        AuthError(
          message: message,
          retryAt: error.statusCode == 429 && seconds > 0
              ? DateTime.now().add(Duration(seconds: seconds))
              : null,
        ),
      );
    } catch (_) {
      emit(
        const AuthError(message: 'Could not create your account. Try again.'),
      );
    }
  }

  Future<void> _onLoggedOut(LoggedOut event, Emitter<AuthState> emit) async {
    _webSocketService.disableReconnection();
    _webSocketService.disconnect();

    await DioClient().clearTokens();
    emit(const AuthUnauthenticated());
  }

  Future<void> _onCheckAuthStatus(
    CheckAuthStatus event,
    Emitter<AuthState> emit,
  ) async {
    switch (await DioClient().restoreSession()) {
      case SessionRestore.authenticated:
        _webSocketService.enableReconnection();
        await _webSocketService.connect();
        emit(const AuthAuthenticated());
      case SessionRestore.signInRequired:
        _webSocketService.disableReconnection();
        _webSocketService.disconnect();
        emit(const AuthUnauthenticated());
      case SessionRestore.unavailable:
        emit(
          const AuthError(
            message: 'Could not restore your session. Try again.',
          ),
        );
    }
  }

  @override
  Future<void> close() {
    _webSocketService.dispose();
    return super.close();
  }
}
