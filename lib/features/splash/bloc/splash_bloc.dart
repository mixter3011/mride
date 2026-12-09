import 'package:bloc/bloc.dart';

import '../../../core/network/dio_client.dart';
import 'splash_event.dart';
import 'splash_state.dart';

class SplashBloc extends Bloc<SplashEvent, SplashState> {
  SplashBloc({DioClient? client})
    : _client = client ?? DioClient(),
      super(SplashInitial()) {
    on<AppStarted>(_onAppStarted);
  }

  final DioClient _client;

  Future<void> _onAppStarted(
    AppStarted event,
    Emitter<SplashState> emit,
  ) async {
    emit(SplashInitial());
    final result = await _client.restoreSession();
    emit(switch (result) {
      SessionRestore.authenticated => SplashAuthenticated(),
      SessionRestore.signInRequired => SplashUnauthenticated(),
      SessionRestore.unavailable => SplashUnavailable(),
    });
  }
}
