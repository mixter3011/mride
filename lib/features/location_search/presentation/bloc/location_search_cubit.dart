import 'dart:async';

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

abstract class PlacesAutocompleteClient {
  Future<List<PlaceItem>> autocomplete(
    String query, {
    required String sessionToken,
    LatLng? biasCenter,
  });

  Future<PlaceItem?> fetchDetails(
    String placeId, {
    required String sessionToken,
    String? fallbackLabel,
    String? fallbackAddress,
  });

  void cancelInFlight();
}

class GooglePlacesAutocompleteClient implements PlacesAutocompleteClient {
  GooglePlacesAutocompleteClient(this._service);

  final GoogleMapsLocationService _service;

  @override
  Future<List<PlaceItem>> autocomplete(
    String query, {
    required String sessionToken,
    LatLng? biasCenter,
  }) => _service.autocompletePlaces(
    query,
    sessionToken: sessionToken,
    biasCenter: biasCenter,
  );

  @override
  Future<PlaceItem?> fetchDetails(
    String placeId, {
    required String sessionToken,
    String? fallbackLabel,
    String? fallbackAddress,
  }) => _service.fetchPlaceDetails(
    placeId,
    sessionToken: sessionToken,
    fallbackLabel: fallbackLabel,
    fallbackAddress: fallbackAddress,
  );

  @override
  void cancelInFlight() => _service.cancelInFlightAutocomplete();
}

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
    this.networkPredictions = const [],
    this.isLoadingInitial = false,
    this.initialError,
    this.isSearchingNetwork = false,
    this.isResolvingDetails = false,
    this.networkError,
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
  final List<PlaceItem> networkPredictions;
  final bool isLoadingInitial;
  final String? initialError;
  final bool isSearchingNetwork;
  final bool isResolvingDetails;
  final String? networkError;
  final bool isLocatingCurrent;
  final String? locationNotice;

  String get activeQuery =>
      activeField == LocationField.pickup ? pickupQuery : destinationQuery;

  bool get hasBothSelected => pickup != null && destination != null;

  bool get showGoogleAttribution =>
      activeQuery.trim().isNotEmpty && networkPredictions.isNotEmpty;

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

  /// Network predictions de-duplicated against instant local matches.
  List<PlaceItem> deduplicatedPredictions(List<PlaceItem> localMatches) {
    if (networkPredictions.isEmpty) return const [];
    final localKeys = localMatches
        .map((p) => p.address.trim().toLowerCase())
        .toSet();
    return networkPredictions
        .where((p) => !localKeys.contains(p.address.trim().toLowerCase()))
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
    List<PlaceItem>? networkPredictions,
    bool? isLoadingInitial,
    String? initialError,
    bool clearInitialError = false,
    bool? isSearchingNetwork,
    bool? isResolvingDetails,
    String? networkError,
    bool clearNetworkError = false,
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
      networkPredictions: networkPredictions ?? this.networkPredictions,
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      initialError: clearInitialError
          ? null
          : (initialError ?? this.initialError),
      isSearchingNetwork: isSearchingNetwork ?? this.isSearchingNetwork,
      isResolvingDetails: isResolvingDetails ?? this.isResolvingDetails,
      networkError: clearNetworkError
          ? null
          : (networkError ?? this.networkError),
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
    PlacesAutocompleteClient? autocompleteClient,
    CurrentLocationResolver? currentLocationResolver,
    LocationSearchArgs? initialArgs,
    Duration debounceDuration = const Duration(milliseconds: 200),
    String Function()? sessionTokenGenerator,
  }) : _locationService = locationService,
       _autocompleteClient =
           autocompleteClient ??
           (locationService == null
               ? null
               : GooglePlacesAutocompleteClient(locationService)),
       _currentLocationResolver = currentLocationResolver,
       _biasCenter = initialArgs?.biasCenter,
       _debounceDuration = debounceDuration,
       _sessionTokenGenerator =
           sessionTokenGenerator ?? generatePlacesSessionToken,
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
  final PlacesAutocompleteClient? _autocompleteClient;
  final CurrentLocationResolver? _currentLocationResolver;
  final LatLng? _biasCenter;
  final Duration _debounceDuration;
  final String Function() _sessionTokenGenerator;

  Timer? _debounceTimer;
  int _searchSequence = 0;
  String? _sessionToken;

  String _ensureSessionToken() => _sessionToken ??= _sessionTokenGenerator();

  void _rotateSessionToken() {
    _sessionToken = null;
  }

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
    _cancelPendingAutocomplete();
    emit(
      state.copyWith(
        activeField: field,
        networkPredictions: const [],
        isSearchingNetwork: false,
        clearNetworkError: true,
        clearLocationNotice: true,
      ),
    );
  }

  void onQueryChanged(LocationField field, String value) {
    final trimmed = value.trim();
    if (field == LocationField.pickup) {
      emit(
        state.copyWith(
          activeField: LocationField.pickup,
          pickupQuery: value,
          clearPickup: trimmed.isEmpty,
          networkPredictions: trimmed.isEmpty
              ? const []
              : state.networkPredictions,
          isSearchingNetwork: trimmed.isNotEmpty && _autocompleteClient != null,
          clearNetworkError: true,
          clearLocationNotice: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          activeField: LocationField.destination,
          destinationQuery: value,
          clearDestination: trimmed.isEmpty,
          networkPredictions: trimmed.isEmpty
              ? const []
              : state.networkPredictions,
          isSearchingNetwork: trimmed.isNotEmpty && _autocompleteClient != null,
          clearNetworkError: true,
          clearLocationNotice: true,
        ),
      );
    }

    _scheduleAutocomplete(trimmed);
  }

  void clearField(LocationField field) {
    onQueryChanged(field, '');
  }

  void retrySearch() {
    final query = state.activeQuery.trim();
    if (query.isEmpty) return;
    emit(state.copyWith(isSearchingNetwork: true, clearNetworkError: true));
    _executeAutocomplete(query);
  }

  void _cancelPendingAutocomplete() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _searchSequence++;
    _autocompleteClient?.cancelInFlight();
  }

  void _scheduleAutocomplete(String trimmedQuery) {
    _cancelPendingAutocomplete();
    if (trimmedQuery.isEmpty || _autocompleteClient == null) return;

    final sequence = _searchSequence;
    _debounceTimer = Timer(_debounceDuration, () {
      if (isClosed || sequence != _searchSequence) return;
      _executeAutocomplete(trimmedQuery, expectedSequence: sequence);
    });
  }

  Future<void> _executeAutocomplete(
    String query, {
    int? expectedSequence,
  }) async {
    final client = _autocompleteClient;
    if (client == null) return;
    final sequence = expectedSequence ?? ++_searchSequence;
    final token = _ensureSessionToken();

    try {
      final predictions = await client.autocomplete(
        query,
        sessionToken: token,
        biasCenter: _biasCenter,
      );
      if (isClosed || sequence != _searchSequence) return;
      emit(
        state.copyWith(
          networkPredictions: predictions,
          isSearchingNetwork: false,
          clearNetworkError: true,
        ),
      );
    } catch (e) {
      if (isClosed || sequence != _searchSequence) return;
      emit(
        state.copyWith(
          networkPredictions: const [],
          isSearchingNetwork: false,
          networkError: _friendlyError(e),
        ),
      );
    }
  }

  /// Resolves Place Details ONLY when selecting an autocomplete prediction,
  /// using the active session token, then rotates the session token.
  Future<LocationSearchResult?> selectPlaceAsync(PlaceItem place) async {
    _cancelPendingAutocomplete();

    var resolved = place;
    final client = _autocompleteClient;
    if (place.source == PlaceSource.autocomplete &&
        !place.hasCoordinates &&
        place.placeId != null &&
        client != null) {
      emit(state.copyWith(isResolvingDetails: true, clearNetworkError: true));
      final token = _ensureSessionToken();
      try {
        final detailed = await client.fetchDetails(
          place.placeId!,
          sessionToken: token,
          fallbackLabel: place.label,
          fallbackAddress: place.address,
        );
        if (detailed != null) {
          resolved = detailed;
        }
      } catch (_) {
        // Keep the prediction label/address if details fail transiently.
      } finally {
        _rotateSessionToken();
        if (!isClosed) {
          emit(state.copyWith(isResolvingDetails: false));
        }
      }
    } else if (place.source == PlaceSource.autocomplete) {
      _rotateSessionToken();
    }

    if (isClosed) return null;
    return selectPlace(resolved);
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
          networkPredictions: const [],
          isSearchingNetwork: false,
          clearNetworkError: true,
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
          networkPredictions: const [],
          isSearchingNetwork: false,
          clearNetworkError: true,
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
    _cancelPendingAutocomplete();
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
    return 'Could not search places right now. Please try again.';
  }

  @override
  Future<void> close() {
    _cancelPendingAutocomplete();
    return super.close();
  }
}
