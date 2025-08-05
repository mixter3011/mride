import 'package:equatable/equatable.dart';
import 'package:geolocator/geolocator.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class SignInRequested extends AuthEvent {
  final String email;
  final String password;
  final String phone;
  final Future<Position> Function() getCurrentLocation;
  final String deviceId;
  final String platform;

  const SignInRequested({
    required this.email,
    required this.password,
    required this.phone,
    required this.getCurrentLocation,
    required this.deviceId,
    required this.platform,
  });

  @override
  List<Object?> get props => [email, password, phone, deviceId, platform];
}

class LoggedOut extends AuthEvent {
  const LoggedOut();
}

class CheckAuthStatus extends AuthEvent {
  const CheckAuthStatus();
}

class EmailVerificationCompleted extends AuthEvent {
  final Future<Position> Function() getCurrentLocation;

  const EmailVerificationCompleted({required this.getCurrentLocation});
}
