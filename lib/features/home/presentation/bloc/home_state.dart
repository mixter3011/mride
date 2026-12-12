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
  final int? selectedRideId;
  final List<LatLng> selectedRoutePoints;
  final bool selectedRouteIsFallback;
  final String? pickupLabel;
  final bool ridesRefreshFailed;
  final bool isRefreshingRides;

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
    this.selectedRideId,
    this.selectedRoutePoints = const [],
    this.selectedRouteIsFallback = false,
    this.pickupLabel,
    this.ridesRefreshFailed = false,
    this.isRefreshingRides = false,
  });

  HomeLoaded copyWith({
    Set<Marker>? markers,
    Set<Polyline>? polylines,
    List<RideData>? nearbyRides,
    List<RideData>? joinedRides,
    List<RideData>? searchResults,
    bool? isSearchMode,
    int? selectedRideId,
    bool clearSelectedRide = false,
    List<LatLng>? selectedRoutePoints,
    bool? selectedRouteIsFallback,
    String? pickupLabel,
    bool? ridesRefreshFailed,
    bool? isRefreshingRides,
  }) {
    return HomeLoaded(
      user: user,
      userLocation: userLocation,
      markers: markers ?? this.markers,
      polylines: polylines ?? this.polylines,
      nearbyRides: nearbyRides ?? this.nearbyRides,
      joinedRides: joinedRides ?? this.joinedRides,
      currentUserId: currentUserId,
      searchResults: searchResults ?? this.searchResults,
      isSearchMode: isSearchMode ?? this.isSearchMode,
      selectedRideId: clearSelectedRide
          ? null
          : (selectedRideId ?? this.selectedRideId),
      selectedRoutePoints: clearSelectedRide
          ? const []
          : (selectedRoutePoints ?? this.selectedRoutePoints),
      selectedRouteIsFallback: clearSelectedRide
          ? false
          : (selectedRouteIsFallback ?? this.selectedRouteIsFallback),
      pickupLabel: pickupLabel ?? this.pickupLabel,
      ridesRefreshFailed: ridesRefreshFailed ?? this.ridesRefreshFailed,
      isRefreshingRides: isRefreshingRides ?? this.isRefreshingRides,
    );
  }
}

class HomeError extends HomeState {
  final String message;
  HomeError(this.message);
}

class HomeLoggedOut extends HomeState {}
