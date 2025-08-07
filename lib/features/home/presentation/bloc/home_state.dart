part of 'home_cubit.dart';

abstract class HomeState {}

class HomeInitial extends HomeState {}

class HomeLoading extends HomeState {}

class HomeLoaded extends HomeState {
  final UserEntity user;
  final LatLng userLocation;
  final Set<Marker> markers;

  HomeLoaded({
    required this.user,
    required this.userLocation,
    required this.markers,
  });
}

class HomeError extends HomeState {
  final String message;
  HomeError(this.message);
}

class HomeLoggedOut extends HomeState {}
