import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/features/location_search/data/places_repository.dart';
import 'package:mride/features/location_search/domain/place_item.dart';

enum CurrentLocationOutcomeStatus {
  ok,
  permissionDenied,
  serviceDisabled,
  error,
}

class CurrentLocationOutcome {
  const CurrentLocationOutcome({
    required this.status,
    this.place,
    this.message,
  });

  final CurrentLocationOutcomeStatus status;
  final PlaceItem? place;
  final String? message;
}

typedef CurrentLocationResolver = Future<CurrentLocationOutcome> Function();

class LocationSearchState {
  const LocationSearchState({
    this.activeField = LocationField.destination,
    this.pickup,
    this.destination,
    this.pickupQuery = '',
    this.destinationQuery = '',
    this.savedPlaces = const [],
    this.recentPlaces = const [],
    this.campusPlace,
    this.isLoadingInitial = false,
    this.initialError,
    this.isLocatingCurrent = false,
    this.locationNotice,
  });

  final LocationField activeField;
  final PlaceItem? pickup;
  final PlaceItem? destination;
  final String pickupQuery;
  final String destinationQuery;
  final List<PlaceItem> savedPlaces;
  final List<PlaceItem> recentPlaces;
  final PlaceItem? campusPlace;
  final bool isLoadingInitial;
  final String? initialError;
  final bool isLocatingCurrent;
  final String? locationNotice;

  String get activeQuery =>
      activeField == LocationField.pickup ? pickupQuery : destinationQuery;

  bool get hasBothSelected => pickup != null && destination != null;

  /// Filters saved, campus, and recent places locally for instant first paint.
  List<PlaceItem> filteredLocalMatches(String query) {
    final needle = query.trim().toLowerCase();
    final all = <PlaceItem>[
      ...savedPlaces,
      if (campusPlace != null) campusPlace!,
      ...recentPlaces,
    ];
    if (needle.isEmpty) return all;
    return all
        .where(
          (p) =>
              p.label.toLowerCase().contains(needle) ||
              p.address.toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }

  LocationSearchState copyWith({
    LocationField? activeField,
    PlaceItem? pickup,
    bool clearPickup = false,
    PlaceItem? destination,
    bool clearDestination = false,
    String? pickupQuery,
    String? destinationQuery,
    List<PlaceItem>? savedPlaces,
    List<PlaceItem>? recentPlaces,
    PlaceItem? campusPlace,
    bool clearCampus = false,
    bool? isLoadingInitial,
    String? initialError,
    bool clearInitialError = false,
    bool? isLocatingCurrent,
    String? locationNotice,
    bool clearLocationNotice = false,
  }) {
    return LocationSearchState(
      activeField: activeField ?? this.activeField,
      pickup: clearPickup ? null : (pickup ?? this.pickup),
      destination: clearDestination ? null : (destination ?? this.destination),
      pickupQuery: pickupQuery ?? this.pickupQuery,
      destinationQuery: destinationQuery ?? this.destinationQuery,
      savedPlaces: savedPlaces ?? this.savedPlaces,
      recentPlaces: recentPlaces ?? this.recentPlaces,
      campusPlace: clearCampus ? null : (campusPlace ?? this.campusPlace),
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      initialError: clearInitialError
          ? null
          : (initialError ?? this.initialError),
      isLocatingCurrent: isLocatingCurrent ?? this.isLocatingCurrent,
      locationNotice: clearLocationNotice
          ? null
          : (locationNotice ?? this.locationNotice),
    );
  }
}

class LocationSearchCubit extends Cubit<LocationSearchState> {
  LocationSearchCubit(
    this._placesRepository, {
    GoogleMapsLocationService? locationService,
    CurrentLocationResolver? currentLocationResolver,
    LocationSearchArgs? initialArgs,
  }) : _locationService = locationService,
       _currentLocationResolver = currentLocationResolver,
       super(
         LocationSearchState(
           activeField: initialArgs?.initialField ?? LocationField.destination,
           pickup: initialArgs?.initialPickup,
           destination: initialArgs?.initialDestination,
           pickupQuery: initialArgs?.initialPickup?.displayTitle ?? '',
           destinationQuery:
               initialArgs?.initialDestination?.displayTitle ?? '',
         ),
       );

  final PlacesRepository _placesRepository;
  final GoogleMapsLocationService? _locationService;
  final CurrentLocationResolver? _currentLocationResolver;

  Future<void> loadInitialPlaces() async {
    emit(state.copyWith(isLoadingInitial: true, clearInitialError: true));

    List<PlaceItem> saved = const [];
    List<PlaceItem> recent = const [];
    PlaceItem? campus;
    var failures = 0;
    Object? lastError;

    await Future.wait([
      _placesRepository.getSavedPlaces().then((v) => saved = v).catchError((
        Object e,
      ) {
        failures++;
        lastError = e;
        return const <PlaceItem>[];
      }),
      _placesRepository.getRecentPlaces().then((v) => recent = v).catchError((
        Object e,
      ) {
        failures++;
        lastError = e;
        return const <PlaceItem>[];
      }),
      _placesRepository.getCampusPlace().then((v) => campus = v).catchError((
        Object e,
      ) {
        failures++;
        lastError = e;
        return null;
      }),
    ]);

    if (isClosed) return;

    final allFailed = failures == 3 && saved.isEmpty && recent.isEmpty;
    emit(
      state.copyWith(
        savedPlaces: saved,
        recentPlaces: recent,
        campusPlace: campus,
        clearCampus: campus == null,
        isLoadingInitial: false,
        initialError: allFailed ? _friendlyError(lastError) : null,
        clearInitialError: !allFailed,
      ),
    );
  }

  void setActiveField(LocationField field) {
    if (state.activeField == field) return;
    emit(state.copyWith(activeField: field, clearLocationNotice: true));
  }

  void onQueryChanged(LocationField field, String value) {
    if (field == LocationField.pickup) {
      emit(
        state.copyWith(
          activeField: LocationField.pickup,
          pickupQuery: value,
          clearPickup: value.trim().isEmpty,
          clearLocationNotice: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          activeField: LocationField.destination,
          destinationQuery: value,
          clearDestination: value.trim().isEmpty,
          clearLocationNotice: true,
        ),
      );
    }
  }

  void clearField(LocationField field) {
    onQueryChanged(field, '');
  }

  /// Applies [place] to the active field. Returns a completed
  /// [LocationSearchResult] when both pickup and destination are ready.
  LocationSearchResult? selectPlace(PlaceItem place) {
    if (state.activeField == LocationField.pickup) {
      final nextDest = state.destination;
      emit(
        state.copyWith(
          pickup: place,
          pickupQuery: place.displayTitle,
          activeField: nextDest == null
              ? LocationField.destination
              : LocationField.pickup,
          clearLocationNotice: true,
        ),
      );
      if (nextDest != null) {
        return LocationSearchResult(pickup: place, destination: nextDest);
      }
      return null;
    } else {
      final nextPickup = state.pickup;
      emit(
        state.copyWith(
          destination: place,
          destinationQuery: place.displayTitle,
          activeField: nextPickup == null
              ? LocationField.pickup
              : LocationField.destination,
          clearLocationNotice: true,
        ),
      );
      if (nextPickup != null) {
        return LocationSearchResult(pickup: nextPickup, destination: place);
      }
      return null;
    }
  }

  Future<LocationSearchResult?> useCurrentLocation() async {
    emit(state.copyWith(isLocatingCurrent: true, clearLocationNotice: true));

    final outcome = _currentLocationResolver != null
        ? await _currentLocationResolver()
        : await _resolveDeviceLocation();

    if (isClosed) return null;

    if (outcome.status == CurrentLocationOutcomeStatus.ok &&
        outcome.place != null) {
      emit(state.copyWith(isLocatingCurrent: false));
      return selectPlace(outcome.place!);
    }

    emit(
      state.copyWith(
        isLocatingCurrent: false,
        locationNotice:
            outcome.message ??
            'Could not read your current location. Enter a place or choose on the map.',
      ),
    );
    return null;
  }

  Future<CurrentLocationOutcome> _resolveDeviceLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const CurrentLocationOutcome(
          status: CurrentLocationOutcomeStatus.serviceDisabled,
          message:
              'Location services are turned off. Enable GPS to use your current location.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const CurrentLocationOutcome(
          status: CurrentLocationOutcomeStatus.permissionDenied,
          message:
              'Location permission is needed to fill your pickup automatically. Allow access in Settings or enter an address.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      final latLng = LatLng(position.latitude, position.longitude);
      final address = await _locationService?.reverseGeocode(latLng);
      final resolved = (address != null && address.trim().isNotEmpty)
          ? address.trim()
          : 'Current location';

      return CurrentLocationOutcome(
        status: CurrentLocationOutcomeStatus.ok,
        place: PlaceItem(
          label: 'Current location',
          address: resolved,
          latitude: position.latitude,
          longitude: position.longitude,
          source: PlaceSource.currentLocation,
        ),
      );
    } catch (_) {
      return const CurrentLocationOutcome(
        status: CurrentLocationOutcomeStatus.error,
        message:
            'Could not determine your current location right now. Try again or type an address.',
      );
    }
  }

  String _friendlyError(Object? error) {
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('network') ||
        text.contains('offline')) {
      return 'You are offline. Reconnect to book or message.';
    }
    return 'Could not load saved places right now. Please try again.';
  }
}
