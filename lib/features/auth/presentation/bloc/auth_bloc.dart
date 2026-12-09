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
    emit(const AuthLoading());

    try {
      final user = await repository.signIn(
        email: event.email,
        password: event.password,
        phone: event.phone,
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
    } catch (e) {
      emit(AuthError(message: e.toString()));
    }
  }

  Future<void> _onSignUpRequested(
    SignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());

    try {
      final user = await repository.signUp(
        fullName: event.fullName,
        email: event.email,
        password: event.password,
        confirmPassword: event.confirmPassword,
        phone: event.phone,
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
    } catch (e) {
      emit(AuthError(message: e.toString()));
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
    final isAuthenticated = await DioClient().isAuthenticated();
    if (!isAuthenticated) {
      _webSocketService.disableReconnection();
      _webSocketService.disconnect();
      emit(const AuthUnauthenticated());
      return;
    }

    try {
      await DioClient().get('/auth/profile');

      _webSocketService.enableReconnection();

      await Future.delayed(const Duration(milliseconds: 300));

      await _webSocketService.connect();

      emit(const AuthAuthenticated(user: null));
    } catch (e) {
      final refreshToken = await DioClient().getRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        final refreshed = await DioClient().handleTokenRefresh();
        if (refreshed) {
          try {
            await DioClient().get('/auth/profile');

            _webSocketService.enableReconnection();

            await Future.delayed(const Duration(milliseconds: 300));

            await _webSocketService.connect();

            emit(const AuthAuthenticated(user: null));
            return;
          } catch (e) {}
        }
      }

      _webSocketService.disableReconnection();
      _webSocketService.disconnect();
      await DioClient().clearTokens();
      emit(const AuthUnauthenticated());
    }
  }

  @override
  Future<void> close() {
    _webSocketService.dispose();
    return super.close();
  }
}
