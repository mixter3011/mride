import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';

abstract class HomeState {}

class HomeInitial extends HomeState {}

class HomeLoading extends HomeState {}

class HomeLoaded extends HomeState {
  final UserEntity user;
  final LatLng userLocation;
  final Set<Marker> markers;
  final Set<Polyline> polylines;
  final List<RideData> nearbyRides;
  final List<RideData> joinedRides;
  final String currentUserId;
  final List<RideData> searchResults;
  final bool isSearchMode;

  HomeLoaded({
    required this.user,
    required this.userLocation,
    required this.markers,
    required this.polylines,
    required this.nearbyRides,
    this.joinedRides = const [],
    required this.currentUserId,
    this.searchResults = const [],
    this.isSearchMode = false,
  });
}

class HomeError extends HomeState {
  final String message;
  HomeError(this.message);
}

class HomeLoggedOut extends HomeState {}
