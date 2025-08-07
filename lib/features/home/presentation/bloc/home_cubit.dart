import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import '../../../../core/services/maps_cache.dart';

part 'home_state.dart';

class HomeCubit extends Cubit<HomeState> {
  final UserRepository _userRepository;
  final MapCacheService _mapCacheService = MapCacheService();
  GoogleMapController? _mapController;

  HomeCubit(this._userRepository) : super(HomeInitial());

  GoogleMapController? get mapController => _mapController;

  void setMapController(GoogleMapController controller) {
    _mapController = controller;
    _loadCachedMapStyle();
    _loadCachedCameraPosition();
  }

  Future<void> loadUserProfile() async {
    emit(HomeLoading());
    try {
      final user = await _userRepository.getUserProfile();

      CameraPosition? cachedPosition = await _mapCacheService
          .getCachedCameraPosition();

      final userLocation = user.latitude != null && user.longitude != null
          ? LatLng(user.latitude!, user.longitude!)
          : const LatLng(28.4089, 77.3178);

      final initialPosition = cachedPosition?.target ?? userLocation;
      final initialZoom = cachedPosition?.zoom ?? 14.0;

      Set<Marker>? cachedMarkers = await _mapCacheService.getCachedMarkers();

      final markers =
          cachedMarkers ??
          <Marker>{
            Marker(
              markerId: const MarkerId('user_location'),
              position: userLocation,
              infoWindow: InfoWindow(
                title: user.name,
                snippet: 'Your Location',
              ),
            ),
          };

      if (cachedMarkers == null) {
        await _mapCacheService.cacheMarkers(markers);
      }

      emit(
        HomeLoaded(
          user: user,
          userLocation: LatLng(
            initialPosition.latitude,
            initialPosition.longitude,
          ),
          markers: markers,
        ),
      );
    } catch (e) {
      emit(HomeError(e.toString()));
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
      emit(HomeLoggedOut());
    } catch (e) {
      emit(HomeError('Logout failed: $e'));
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
      updatedMarkers.add(marker);

      await _mapCacheService.cacheMarkers(updatedMarkers);

      emit(
        HomeLoaded(
          user: currentState.user,
          userLocation: currentState.userLocation,
          markers: updatedMarkers,
        ),
      );
    }
  }
}
