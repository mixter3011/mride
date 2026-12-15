import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import '../../../../core/services/maps_cache.dart';

class HomeCubit extends Cubit<HomeState> {
  final UserRepository _userRepository;
  final RideService _rideService;
  final NotificationRepository _notificationRepository;
  final GoogleMapsLocationService? _locationService;
  final RoutePolylineCache? _routeCache;
  final MapCacheService _mapCacheService = MapCacheService();
  GoogleMapController? _mapController;
  int _unreadNotificationCount = 0;
  int _routeRequestToken = 0;
  int _ridesRefreshRequest = 0;
  final _realtimeSubscriptions = <StreamSubscription<void>>[];

  int get unreadNotificationCount => _unreadNotificationCount;

  HomeCubit(
    this._userRepository,
    this._rideService,
    this._notificationRepository, {
    RealtimeService? realtime,
    GoogleMapsLocationService? locationService,
    RoutePolylineCache? routeCache,
  }) : _locationService = locationService,
       _routeCache =
           routeCache ??
           (locationService == null
               ? null
               : RoutePolylineCache(fetcher: locationService.getRoutePoints)),
       super(HomeInitial()) {
    if (realtime != null) {
      _realtimeSubscriptions.add(
        realtime.rideRefresh.listen((_) => refreshRides()),
      );
      _realtimeSubscriptions.add(realtime.resync.listen((_) => refreshRides()));
    }
  }

  GoogleMapController? get mapController => _mapController;

  @override
  void emit(HomeState state) {
    if (!isClosed) {
      super.emit(state);
    }
  }

  HomeLoaded? get _loaded {
    final current = state;
    return current is HomeLoaded ? current : null;
  }

  void setMapController(GoogleMapController controller) {
    _mapController = controller;
    _loadCachedMapStyle();
    _loadCachedCameraPosition();
  }

  void updateUnreadNotificationCount(int count) {
    _unreadNotificationCount = count;
    final current = _loaded;
    if (current != null) {
      emit(current.copyWith());
    }
  }

  Future<void> refreshUnreadCount() async {
    if (isClosed) return;
    try {
      final count = await _notificationRepository.getUnreadCount();
      updateUnreadNotificationCount(count);
    } catch (e) {
      debugPrint('Failed to refresh unread count: $e');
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

      if (_mapController != null) {
        final initialCameraPosition = CameraPosition(
          target: userLocation,
          zoom: 14.0,
        );
        await _mapController!.animateCamera(
          CameraUpdate.newCameraPosition(initialCameraPosition),
        );
        await _mapCacheService.cacheCameraPosition(initialCameraPosition);
      }

      var ridesRefreshFailed = false;
      List<RideData> joinedRides = [];
      try {
        joinedRides = await _rideService.getMyRides();
      } catch (e) {
        ridesRefreshFailed = true;
      }

      List<RideData> nearbyRides = [];
      try {
        final allNearbyRides = await _fetchNearbyRides(userLocation);
        nearbyRides = _withoutJoined(allNearbyRides, joinedRides);
      } catch (e) {
        ridesRefreshFailed = true;
      }

      await refreshUnreadCount();

      emit(
        HomeLoaded(
          user: user,
          userLocation: userLocation,
          markers: <Marker>{},
          polylines: <Polyline>{},
          nearbyRides: nearbyRides,
          joinedRides: joinedRides,
          currentUserId: user.id,
          ridesRefreshFailed: ridesRefreshFailed,
        ),
      );
      _loadPickupLabel(userLocation);
    } catch (e) {
      emit(HomeError(e.toString()));
    }
  }

  Future<void> _loadPickupLabel(LatLng location) async {
    final service = _locationService;
    if (service == null) return;
    final label = await service.reverseGeocode(location);
    final current = _loaded;
    if (label != null && label.isNotEmpty && current != null) {
      emit(current.copyWith(pickupLabel: label));
    }
  }

  List<RideData> _withoutJoined(List<RideData> all, List<RideData> joined) {
    return all
        .where((r) => !joined.any((j) => j.ride.id == r.ride.id))
        .toList();
  }

  Future<void> searchRidesByText(String from, String to) async {
    final current = _loaded;
    if (current == null) return;

    try {
      final searchResults = await _rideService.searchRidesByText(
        from: from,
        to: to,
        currentUserId: current.currentUserId,
      );
      final latest = _loaded;
      if (latest == null) return;
      emit(latest.copyWith(searchResults: searchResults, isSearchMode: true));
    } catch (e) {
      debugPrint('Search error: $e');
      final latest = _loaded;
      if (latest == null) return;
      emit(latest.copyWith(searchResults: [], isSearchMode: true));
    }
  }

  void clearSearch() {
    final current = _loaded;
    if (current == null) return;
    emit(current.copyWith(searchResults: [], isSearchMode: false));
  }

  Future<void> refreshRides() async {
    final current = _loaded;
    if (current == null) return;

    final request = ++_ridesRefreshRequest;
    emit(current.copyWith(isRefreshingRides: true));
    var failed = false;
    final results = await Future.wait([
      _rideService.getMyRides().catchError((_) {
        failed = true;
        return current.joinedRides;
      }),
      _fetchNearbyRides(current.userLocation).catchError((_) {
        failed = true;
        return current.nearbyRides;
      }),
    ]);

    final latest = _loaded;
    if (latest == null || request != _ridesRefreshRequest || isClosed) return;
    final joinedRides = results[0];
    emit(
      latest.copyWith(
        nearbyRides: _withoutJoined(results[1], joinedRides),
        joinedRides: joinedRides,
        ridesRefreshFailed: failed,
        isRefreshingRides: false,
      ),
    );
    await refreshUnreadCount();
  }

  /// Joins a ride through the existing [RideService] and refreshes the lists.
  /// Returns true on success.
  Future<bool> joinRide(int rideId) async {
    final success = await _rideService.joinRide(rideId);
    if (success) {
      await refreshRides();
    }
    return success;
  }

  List<HomeRideItem> orderedItemsFor(HomeLoaded loaded) {
    return buildHomeRideItems(
      nearby: loaded.nearbyRides,
      mine: loaded.joinedRides,
      currentUserId: loaded.currentUserId,
      searchResults: loaded.searchResults,
      isSearchMode: loaded.isSearchMode,
    );
  }

  RideData? findRideById(int rideId) {
    final current = _loaded;
    if (current == null) return null;
    for (final item in orderedItemsFor(current)) {
      if (item.id == rideId) return item.data;
    }
    return null;
  }

  Future<void> selectRide(int? rideId, {bool panCamera = true}) async {
    final current = _loaded;
    if (current == null) return;

    if (rideId == null) {
      _routeRequestToken++;
      if (current.selectedRideId != null ||
          current.selectedRoutePoints.isNotEmpty) {
        emit(current.copyWith(clearSelectedRide: true));
      }
      return;
    }

    final rideData = findRideById(rideId);
    if (current.selectedRideId != rideId) {
      emit(
        current.copyWith(
          selectedRideId: rideId,
          selectedRoutePoints: const [],
          selectedRouteIsFallback: false,
        ),
      );
    }

    if (rideData == null) return;

    final origin = LatLng(
      rideData.ride.fromLatitude,
      rideData.ride.fromLongitude,
    );
    final destination = LatLng(
      rideData.ride.toLatitude,
      rideData.ride.toLongitude,
    );

    if (panCamera && _mapController != null) {
      _fitPairBounds(origin, destination);
    }

    final cache = _routeCache;
    if (cache == null) return;

    final token = ++_routeRequestToken;
    final result = await cache.getRoute(origin, destination);
    if (isClosed || token != _routeRequestToken) return;
    final latest = _loaded;
    if (latest == null || latest.selectedRideId != rideId) return;

    emit(
      latest.copyWith(
        selectedRoutePoints: result.points,
        selectedRouteIsFallback: result.isFallback,
      ),
    );
  }

  void _fitPairBounds(LatLng origin, LatLng destination) {
    final controller = _mapController;
    if (controller == null) return;
    if ((origin.latitude - destination.latitude).abs() < 1e-5 &&
        (origin.longitude - destination.longitude).abs() < 1e-5) {
      controller.animateCamera(CameraUpdate.newLatLngZoom(origin, 14.5));
      return;
    }
    final bounds = LatLngBounds(
      southwest: LatLng(
        math.min(origin.latitude, destination.latitude),
        math.min(origin.longitude, destination.longitude),
      ),
      northeast: LatLng(
        math.max(origin.latitude, destination.latitude),
        math.max(origin.longitude, destination.longitude),
      ),
    );
    controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 96.0));
  }

  Future<List<RideData>> _fetchNearbyRides(LatLng userLocation) async {
    final response = await _rideService.getNearbyRides(
      fromLat: userLocation.latitude,
      fromLng: userLocation.longitude,
      radius: 10,
      windowHours: 168,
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
    final current = _loaded;
    if (current == null) return;

    Set<Marker> updatedMarkers;
    if (showUserMarker) {
      updatedMarkers = Set<Marker>.from(current.markers);
      final userMarker = _createUserMarker(
        current.user,
        current.userLocation,
      ).first;
      updatedMarkers.removeWhere((m) => m.markerId.value == 'user_location');
      updatedMarkers.add(userMarker);
    } else {
      updatedMarkers = current.markers
          .where((m) => m.markerId.value != 'user_location')
          .toSet();
    }

    _mapCacheService.cacheMarkers(updatedMarkers);
    emit(current.copyWith(markers: updatedMarkers));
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
      emit(HomeLoggedOut());
    } catch (e) {
      emit(HomeError('Logout failed: $e'));
    }
  }

  void centerOnUserLocation() {
    final current = _loaded;
    if (current == null) return;
    final newPosition = CameraPosition(
      target: current.userLocation,
      zoom: 16.0,
    );
    _mapController?.animateCamera(CameraUpdate.newCameraPosition(newPosition));
    _mapCacheService.cacheCameraPosition(newPosition);
  }

  Future<void> updateMapStyle(String style) async {
    if (_mapController != null) {
      await _mapController!.setMapStyle(style);
      await _mapCacheService.cacheMapStyle(style);
    }
  }

  Future<void> addMarker(Marker marker) async {
    await addMultipleMarkers({marker});
  }

  Future<void> removeMarker(String markerId) async {
    final current = _loaded;
    if (current == null) return;
    final updated = current.markers
        .where((m) => m.markerId.value != markerId)
        .toSet();
    await _mapCacheService.cacheMarkers(updated);
    emit(current.copyWith(markers: updated));
  }

  void clearRouteMarkers() {
    final current = _loaded;
    if (current == null) return;
    final updated = current.markers
        .where(
          (m) =>
              m.markerId.value != 'departure_location' &&
              m.markerId.value != 'destination_location',
        )
        .toSet();
    _mapCacheService.cacheMarkers(updated);
    emit(current.copyWith(markers: updated));
  }

  Future<void> addMultipleMarkers(Set<Marker> markers) async {
    final current = _loaded;
    if (current == null) return;
    final updated = Set<Marker>.from(current.markers);
    for (final marker in markers) {
      updated.removeWhere((m) => m.markerId == marker.markerId);
      updated.add(marker);
    }
    await _mapCacheService.cacheMarkers(updated);
    emit((_loaded ?? current).copyWith(markers: updated));
  }

  Future<void> addPolyline(Polyline polyline) async {
    final current = _loaded;
    if (current == null) return;
    final updated = Set<Polyline>.from(current.polylines)
      ..removeWhere((p) => p.polylineId.value == 'route')
      ..add(polyline);
    emit(current.copyWith(polylines: updated));
  }

  void clearPolylines() {
    final current = _loaded;
    if (current == null) return;
    emit(current.copyWith(polylines: <Polyline>{}));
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

  Future<void> fitMarkersInView(Set<String> markerIds) async {
    final current = _loaded;
    if (_mapController == null || current == null) return;

    final relevant = current.markers
        .where((m) => markerIds.contains(m.markerId.value))
        .toList();
    if (relevant.length < 2) return;

    var minLat = relevant.first.position.latitude;
    var maxLat = minLat;
    var minLng = relevant.first.position.longitude;
    var maxLng = minLng;

    for (final marker in relevant) {
      minLat = math.min(minLat, marker.position.latitude);
      maxLat = math.max(maxLat, marker.position.latitude);
      minLng = math.min(minLng, marker.position.longitude);
      maxLng = math.max(maxLng, marker.position.longitude);
    }

    await _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        100.0,
      ),
    );
  }

  @override
  Future<void> close() async {
    await Future.wait(
      _realtimeSubscriptions.map((subscription) => subscription.cancel()),
    );
    return super.close();
  }
}
