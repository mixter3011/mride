import 'package:google_maps_flutter/google_maps_flutter.dart';

enum PlaceSource {
  saved,
  recent,
  campus,
  currentLocation,
  mapPin,
  autocomplete,
}

enum LocationField { pickup, destination }

/// Unified place entry used across saved, recent, campus, current-location,
/// map-pin, and Places Autocomplete results.
class PlaceItem {
  const PlaceItem({
    required this.label,
    required this.address,
    this.latitude,
    this.longitude,
    this.placeId,
    required this.source,
    this.id,
  });

  final String label;
  final String address;
  final double? latitude;
  final double? longitude;
  final String? placeId;
  final PlaceSource source;
  final String? id;

  bool get hasCoordinates => latitude != null && longitude != null;

  LatLng? get latLng => hasCoordinates ? LatLng(latitude!, longitude!) : null;

  String get displayTitle => label.trim().isNotEmpty ? label : address;

  String get displaySubtitle =>
      label.trim().isNotEmpty && address.trim() != label.trim() ? address : '';

  String get searchQueryText => address.trim().isNotEmpty ? address : label;

  PlaceItem copyWith({
    String? label,
    String? address,
    double? latitude,
    double? longitude,
    String? placeId,
    PlaceSource? source,
    String? id,
  }) {
    return PlaceItem(
      label: label ?? this.label,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      placeId: placeId ?? this.placeId,
      source: source ?? this.source,
      id: id ?? this.id,
    );
  }
}

/// Pair returned from `/location-search` when both fields are selected.
class LocationSearchResult {
  const LocationSearchResult({required this.pickup, required this.destination});

  final PlaceItem pickup;
  final PlaceItem destination;
}

/// Optional arguments passed via GoRouter `extra` when opening `/location-search`.
class LocationSearchArgs {
  const LocationSearchArgs({
    this.initialPickup,
    this.initialDestination,
    this.initialField = LocationField.destination,
    this.biasCenter,
  });

  final PlaceItem? initialPickup;
  final PlaceItem? initialDestination;
  final LocationField initialField;
  final LatLng? biasCenter;
}
