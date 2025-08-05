import 'package:flutter_bloc/flutter_bloc.dart';
import 'auth_event.dart';
import 'auth_state.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../../../core/network/dio_client.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepositoryImpl repository;

  AuthBloc()
    : repository = AuthRepositoryImpl(AuthRemoteDataSourceImpl(DioClient())),
      super(const AuthInitial()) {
    on<SignInRequested>(_onSignInRequested);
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

      emit(AuthAuthenticated(user: user));
    } catch (e) {
      emit(AuthError(message: e.toString()));
    }
  }

  Future<void> _onLoggedOut(LoggedOut event, Emitter<AuthState> emit) async {
    await DioClient().clearToken();
    emit(const AuthUnauthenticated());
  }

  Future<void> _onCheckAuthStatus(
    CheckAuthStatus event,
    Emitter<AuthState> emit,
  ) async {
    final isAuthenticated = await DioClient().isAuthenticated();
    if (!isAuthenticated) {
      emit(const AuthUnauthenticated());
      return;
    }

    try {
      await DioClient().get('/user/profile');
      emit(const AuthAuthenticated(user: null));
    } catch (e) {
      await DioClient().clearToken();
      emit(const AuthUnauthenticated());
    }
  }
}
