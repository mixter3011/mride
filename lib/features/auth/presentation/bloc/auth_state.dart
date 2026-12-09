import 'package:equatable/equatable.dart';
import '../../domain/entities/user.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthAuthenticated extends AuthState {
  final User? user;

  const AuthAuthenticated({this.user});

  @override
  List<Object?> get props => [user];
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthError extends AuthState {
  final String message;

  final DateTime? retryAt;

  const AuthError({required this.message, this.retryAt});

  @override
  List<Object?> get props => [message, retryAt];
}

class AuthEmailUnverified extends AuthState {
  final String email;
  final String token;

  const AuthEmailUnverified({required this.email, required this.token});

  @override
  List<Object?> get props => [email, token];
}
