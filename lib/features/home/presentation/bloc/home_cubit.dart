import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import '../../../../core/services/maps_cache.dart';

class HomeCubit extends Cubit<HomeState> {
  final UserRepository _userRepository;
  final RideService _rideService;
  final NotificationRepository _notificationRepository;
  final MapCacheService _mapCacheService = MapCacheService();
  GoogleMapController? _mapController;
  int _unreadNotificationCount = 0;

  int get unreadNotificationCount => _unreadNotificationCount;

  HomeCubit(
    this._userRepository,
    this._rideService,
    this._notificationRepository,
  ) : super(HomeInitial());

  GoogleMapController? get mapController => _mapController;

  @override
  void emit(HomeState state) {
    if (!isClosed) {
      super.emit(state);
    }
  }

  void setMapController(GoogleMapController controller) {
    _mapController = controller;
    _loadCachedMapStyle();
    _loadCachedCameraPosition();
  }

  void updateUnreadNotificationCount(int count) {
    _unreadNotificationCount = count;
    debugPrint('🔢 Updated unread count to: $count');

    if (state is HomeLoaded && !isClosed) {
      final currentState = state as HomeLoaded;
      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: currentState.markers,
          polylines: currentState.polylines,
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  Future<void> refreshUnreadCount() async {
    if (isClosed) return;
    try {
      final dynamic response = await _notificationRepository.getUnreadCount();
      debugPrint('📱 Raw unread count response: $response');

      int count = 0;
      if (response is Map<String, dynamic>) {
        final dynamic data = response['data'];
        if (data is Map<String, dynamic> && data['unread_count'] is int) {
          count = data['unread_count'] as int;
        } else if (response['unread_count'] is int) {
          count = response['unread_count'] as int;
        }
      } else if (response is int) {
        count = response;
      }

      debugPrint('📱 Parsed unread count: $count');
      updateUnreadNotificationCount(count);
    } catch (e) {
      debugPrint('⚠️ Failed to refresh unread count: $e');
    }
  }

  Future<void> loadUserProfile() async {
    if (isClosed) return;

    emit(HomeLoading());
    try {
      final user = await _userRepository.getUserProfile();

      final userLocation = user.latitude != null && user.longitude != null
          ? LatLng(user.latitude!, user.longitude!)
          : const LatLng(28.4089, 77.3178);

      const initialZoom = 14.0;

      final markers = <Marker>{};
      final polylines = <Polyline>{};

      if (_mapController != null) {
        final initialCameraPosition = CameraPosition(
          target: userLocation,
          zoom: initialZoom,
        );
        await _mapController!.animateCamera(
          CameraUpdate.newCameraPosition(initialCameraPosition),
        );
        await _mapCacheService.cacheCameraPosition(initialCameraPosition);
      }

      List<RideData> joinedRides = [];
      try {
        joinedRides = await _rideService.getMyRides();
      } catch (e) {}

      List<RideData> nearbyRides = [];
      try {
        final allNearbyRides = await _fetchNearbyRides(
          userLocation,
          currentUser: user,
        );

        nearbyRides = allNearbyRides.where((rideData) {
          return !joinedRides.any(
            (joinedRide) => joinedRide.ride.id == rideData.ride.id,
          );
        }).toList();
      } catch (e) {}

      await refreshUnreadCount();

      if (!isClosed) {
        emit(
          HomeLoaded(
            user: user,
            userLocation: userLocation,
            markers: markers,
            polylines: polylines,
            nearbyRides: nearbyRides,
            joinedRides: joinedRides,
            currentUserId: user.id,
            searchResults: [],
            isSearchMode: false,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) {
        emit(HomeError(e.toString()));
      }
    }
  }

  Future<void> searchRidesByText(String from, String to) async {
    if (state is! HomeLoaded) return;

    final currentState = state as HomeLoaded;

    try {
      debugPrint('🔍 Searching rides: from=$from, to=$to');

      final searchResults = await _rideService.searchRidesByText(
        from: from,
        to: to,
        currentUserId: currentState.currentUserId,
      );

      debugPrint('🔍 Search results count: ${searchResults.length}');

      if (!isClosed) {
        emit(
          HomeLoaded(
            user: currentState.user,
            userLocation: currentState.userLocation,
            markers: currentState.markers,
            polylines: currentState.polylines,
            nearbyRides: currentState.nearbyRides,
            joinedRides: currentState.joinedRides,
            currentUserId: currentState.currentUserId,
            searchResults: searchResults,
            isSearchMode: true,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Search error: $e');
      if (!isClosed) {
        emit(
          HomeLoaded(
            user: currentState.user,
            userLocation: currentState.userLocation,
            markers: currentState.markers,
            polylines: currentState.polylines,
            nearbyRides: currentState.nearbyRides,
            joinedRides: currentState.joinedRides,
            currentUserId: currentState.currentUserId,
            searchResults: [],
            isSearchMode: true,
          ),
        );
      }
    }
  }

  void clearSearch() {
    if (state is! HomeLoaded) return;

    final currentState = state as HomeLoaded;

    emit(
      HomeLoaded(
        user: currentState.user,
        userLocation: currentState.userLocation,
        markers: currentState.markers,
        polylines: currentState.polylines,
        nearbyRides: currentState.nearbyRides,
        joinedRides: currentState.joinedRides,
        currentUserId: currentState.currentUserId,
        searchResults: [],
        isSearchMode: false,
      ),
    );
  }

  Future<void> refreshRides() async {
    if (state is! HomeLoaded) return;

    final currentState = state as HomeLoaded;

    try {
      final joinedRidesFuture = _rideService.getMyRides();
      final nearbyRidesFuture = _fetchNearbyRides(
        currentState.userLocation,
        currentUser: currentState.user,
      );

      final results = await Future.wait([
        joinedRidesFuture.catchError((e) => <RideData>[]),
        nearbyRidesFuture.catchError((e) => <RideData>[]),
      ]);

      final joinedRides = results[0];
      final allNearbyRides = results[1];

      final nearbyRides = allNearbyRides.where((rideData) {
        return !joinedRides.any(
          (joinedRide) => joinedRide.ride.id == rideData.ride.id,
        );
      }).toList();

      await refreshUnreadCount();

      if (!isClosed) {
        emit(
          HomeLoaded(
            user: currentState.user,
            userLocation: currentState.userLocation,
            markers: currentState.markers,
            polylines: currentState.polylines,
            nearbyRides: nearbyRides,
            joinedRides: joinedRides,
            currentUserId: currentState.currentUserId,
            searchResults: currentState.searchResults,
            isSearchMode: currentState.isSearchMode,
          ),
        );
      }
    } catch (e) {}
  }

  Future<List<RideData>> _fetchNearbyRides(
    LatLng userLocation, {
    UserEntity? currentUser,
  }) async {
    const radiusKm = 10.0;

    final latOffset = radiusKm / 111.0;
    final lngOffset =
        radiusKm / (111.0 * math.cos(userLocation.latitude * math.pi / 180));

    final response = await _rideService.getNearbyRides(
      fromLat: userLocation.latitude,
      fromLng: userLocation.longitude,
      toLat: userLocation.latitude + latOffset,
      toLng: userLocation.longitude + lngOffset,
      radius: radiusKm,
      currentUserId: currentUser?.id.toString(),
    );

    return response.data;
  }

  Set<Marker> _createUserMarker(UserEntity user, LatLng userLocation) {
    return <Marker>{
      Marker(
        markerId: const MarkerId('user_location'),
        position: userLocation,
        infoWindow: InfoWindow(title: user.name, snippet: 'Your Location'),
      ),
    };
  }

  void toggleUserMarker(bool showUserMarker) {
    if (state is HomeLoaded) {
      final currentState = state as HomeLoaded;
      Set<Marker> updatedMarkers;

      if (showUserMarker) {
        updatedMarkers = Set<Marker>.from(currentState.markers);
        final userMarker = _createUserMarker(
          currentState.user,
          currentState.userLocation,
        ).first;
        updatedMarkers.removeWhere(
          (marker) => marker.markerId.value == 'user_location',
        );
        updatedMarkers.add(userMarker);
      } else {
        updatedMarkers = currentState.markers
            .where((marker) => marker.markerId.value != 'user_location')
            .toSet();
      }

      _mapCacheService.cacheMarkers(updatedMarkers);

      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: updatedMarkers,
          polylines: currentState.polylines,
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  Future<void> _loadCachedMapStyle() async {
    final cachedStyle = await _mapCacheService.getCachedMapStyle();
    if (cachedStyle != null && _mapController != null) {
      await _mapController!.setMapStyle(cachedStyle);
    }
  }

  Future<void> _loadCachedCameraPosition() async {
    final cachedPosition = await _mapCacheService.getCachedCameraPosition();
    if (cachedPosition != null && _mapController != null) {
      await _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(cachedPosition),
      );
    }
  }

  Future<void> onCameraMove(CameraPosition position) async {
    await _mapCacheService.cacheCameraPosition(position);
  }

  Future<void> logout() async {
    try {
      await _userRepository.logout();
      await _mapCacheService.clearMapCache();
      if (!isClosed) {
        emit(HomeLoggedOut());
      }
    } catch (e) {
      if (!isClosed) {
        emit(HomeError('Logout failed: $e'));
      }
    }
  }

  void centerOnUserLocation() {
    if (state is HomeLoaded) {
      final loadedState = state as HomeLoaded;
      final newPosition = CameraPosition(
        target: loadedState.userLocation,
        zoom: 16.0,
      );

      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(newPosition),
      );

      _mapCacheService.cacheCameraPosition(newPosition);
    }
  }

  Future<void> updateMapStyle(String style) async {
    if (_mapController != null) {
      await _mapController!.setMapStyle(style);
      await _mapCacheService.cacheMapStyle(style);
    }
  }

  Future<void> addMarker(Marker marker) async {
    if (state is HomeLoaded) {
      final currentState = state as HomeLoaded;
      final updatedMarkers = Set<Marker>.from(currentState.markers);

      updatedMarkers.removeWhere(
        (existingMarker) => existingMarker.markerId == marker.markerId,
      );
      updatedMarkers.add(marker);

      await _mapCacheService.cacheMarkers(updatedMarkers);

      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: updatedMarkers,
          polylines: currentState.polylines,
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  Future<void> removeMarker(String markerId) async {
    if (state is HomeLoaded) {
      final currentState = state as HomeLoaded;
      final updatedMarkers = currentState.markers
          .where((marker) => marker.markerId.value != markerId)
          .toSet();

      await _mapCacheService.cacheMarkers(updatedMarkers);

      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: updatedMarkers,
          polylines: currentState.polylines,
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  void clearRouteMarkers() {
    if (state is HomeLoaded) {
      final currentState = state as HomeLoaded;
      final updatedMarkers = currentState.markers
          .where(
            (marker) =>
                marker.markerId.value != 'departure_location' &&
                marker.markerId.value != 'destination_location',
          )
          .toSet();

      _mapCacheService.cacheMarkers(updatedMarkers);

      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: updatedMarkers,
          polylines: currentState.polylines,
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  Future<void> addMultipleMarkers(Set<Marker> markers) async {
    if (state is HomeLoaded) {
      final currentState = state as HomeLoaded;
      final updatedMarkers = Set<Marker>.from(currentState.markers);

      for (final marker in markers) {
        updatedMarkers.removeWhere(
          (existingMarker) => existingMarker.markerId == marker.markerId,
        );
        updatedMarkers.add(marker);
      }

      await _mapCacheService.cacheMarkers(updatedMarkers);

      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: updatedMarkers,
          polylines: currentState.polylines,
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  Future<void> addPolyline(Polyline polyline) async {
    if (state is HomeLoaded) {
      final currentState = state as HomeLoaded;
      final updatedPolylines = Set<Polyline>.from(currentState.polylines);

      updatedPolylines.removeWhere((poly) => poly.polylineId.value == 'route');
      updatedPolylines.add(polyline);

      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: currentState.markers,
          polylines: updatedPolylines,
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  void clearPolylines() {
    if (state is HomeLoaded) {
      final currentState = state as HomeLoaded;
      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: currentState.markers,
          polylines: <Polyline>{},
          nearbyRides: currentState.nearbyRides,
          joinedRides: currentState.joinedRides,
          currentUserId: currentState.currentUserId,
          searchResults: currentState.searchResults,
          isSearchMode: currentState.isSearchMode,
        ),
      );
    }
  }

  Future<void> showRoute(LatLng start, LatLng end) async {
    if (_mapController == null) return;

    final startMarker = Marker(
      markerId: const MarkerId('departure_location'),
      position: start,
      icon: await _getCustomMarkerIcon('assets/images/car_icon.png'),
      infoWindow: const InfoWindow(title: 'Start Location'),
    );

    final endMarker = Marker(
      markerId: const MarkerId('destination_location'),
      position: end,
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      infoWindow: const InfoWindow(title: 'Destination'),
    );

    await addMultipleMarkers({startMarker, endMarker});

    _calculateDistance(start, end);

    final bounds = LatLngBounds(
      southwest: LatLng(
        math.min(start.latitude, end.latitude),
        math.min(start.longitude, end.longitude),
      ),
      northeast: LatLng(
        math.max(start.latitude, end.latitude),
        math.max(start.longitude, end.longitude),
      ),
    );

    await _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(bounds, 100.0),
    );
  }

  Future<BitmapDescriptor> _getCustomMarkerIcon(String assetPath) async {
    try {
      return await BitmapDescriptor.fromAssetImage(
        const ImageConfiguration(size: Size(48, 48)),
        assetPath,
      );
    } catch (e) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
    }
  }

  double _calculateDistance(LatLng start, LatLng end) {
    const double earthRadius = 6371;

    final double lat1Rad = start.latitude * (math.pi / 180);
    final double lat2Rad = end.latitude * (math.pi / 180);
    final double deltaLatRad =
        (end.latitude - start.latitude) * (math.pi / 180);
    final double deltaLngRad =
        (end.longitude - start.longitude) * (math.pi / 180);

    final double a =
        math.sin(deltaLatRad / 2) * math.sin(deltaLatRad / 2) +
        math.cos(lat1Rad) *
            math.cos(lat2Rad) *
            math.sin(deltaLngRad / 2) *
            math.sin(deltaLngRad / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    final double distance = earthRadius * c;

    return distance;
  }

  Future<void> fitMarkersInView(Set<String> markerIds) async {
    if (_mapController == null || state is! HomeLoaded) return;

    final currentState = state as HomeLoaded;
    final relevantMarkers = currentState.markers
        .where((marker) => markerIds.contains(marker.markerId.value))
        .toList();

    if (relevantMarkers.length < 2) return;

    double minLat = relevantMarkers.first.position.latitude;
    double maxLat = relevantMarkers.first.position.latitude;
    double minLng = relevantMarkers.first.position.longitude;
    double maxLng = relevantMarkers.first.position.longitude;

    for (final marker in relevantMarkers) {
      minLat = math.min(minLat, marker.position.latitude);
      maxLat = math.max(maxLat, marker.position.latitude);
      minLng = math.min(minLng, marker.position.longitude);
      maxLng = math.max(maxLng, marker.position.longitude);
    }

    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );

    await _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(bounds, 100.0),
    );
  }
}
