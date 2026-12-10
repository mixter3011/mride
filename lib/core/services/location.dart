import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import 'package:mride/core/services/location_cache.dart';

class GoogleMapsLocationService {
  static const String _baseUrl = 'https://maps.googleapis.com/maps/api';
  static final String _apiKey = dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '';

  final LocationCacheService _cacheService = LocationCacheService();
  Timer? _debounceTimer;

  Future<List<LocationSuggestion>> searchLocations(String query) async {
    if (query.trim().isEmpty) return [];

    final cachedSuggestions = await _cacheService.getCachedLocationSuggestions(
      query,
    );
    if (cachedSuggestions != null) {
      debugPrint('🎯 Using cached location suggestions for: $query');
      return cachedSuggestions;
    }

    try {
      final url = Uri.parse(
        '$_baseUrl/place/autocomplete/json?input=${Uri.encodeComponent(query)}&key=$_apiKey&types=geocode&components=country:in',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'OK') {
          final List<LocationSuggestion> suggestions = [];

          for (final prediction in data['predictions']) {
            final placeDetails = await _getPlaceDetails(prediction['place_id']);

            suggestions.add(
              LocationSuggestion(
                placeId: prediction['place_id'],
                description: prediction['description'],
                mainText: prediction['structured_formatting']['main_text'],
                secondaryText:
                    prediction['structured_formatting']['secondary_text'] ?? '',
                latitude: placeDetails?.latitude,
                longitude: placeDetails?.longitude,
              ),
            );
          }

          await _cacheService.cacheLocationSuggestions(query, suggestions);
          debugPrint('💾 Cached location suggestions for: $query');

          return suggestions;
        }
      }

      debugPrint('❌ Location search failed: ${response.body}');
      return [];
    } catch (e) {
      debugPrint('❌ Location search error: $e');
      return [];
    }
  }

  Future<LocationSuggestion?> _getPlaceDetails(String placeId) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/place/details/json?place_id=$placeId&key=$_apiKey&fields=geometry,formatted_address,address_components',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'OK') {
          final location = data['result']['geometry']['location'];
          final formattedAddress = data['result']['formatted_address'];

          String simplifiedAddress = _extractSimplifiedAddress(
            data['result']['address_components'],
            formattedAddress,
          );

          return LocationSuggestion(
            placeId: placeId,
            description: simplifiedAddress,
            mainText: '',
            secondaryText: '',
            latitude: location['lat'].toDouble(),
            longitude: location['lng'].toDouble(),
          );
        }
      }
    } catch (e) {
      debugPrint('⚠️ Place details error: $e');
    }
    return null;
  }

  String _extractSimplifiedAddress(
    List<dynamic> addressComponents,
    String fallback,
  ) {
    String? area;
    String? city;
    String? state;

    for (final component in addressComponents) {
      final types = List<String>.from(component['types']);

      if (types.contains('sublocality_level_1') || types.contains('locality')) {
        area ??= component['long_name'];
      } else if (types.contains('administrative_area_level_2')) {
        city ??= component['long_name'];
      } else if (types.contains('administrative_area_level_1')) {
        state ??= component['long_name'];
      }
    }

    List<String> parts = [];
    if (area != null) parts.add(area);
    if (city != null && city != area) parts.add(city);
    if (state != null) parts.add(state);

    if (parts.isNotEmpty) {
      return parts.join(', ');
    }

    return _simplifyFormattedAddress(fallback);
  }

  String _simplifyFormattedAddress(String address) {
    String simplified = address
        .replaceAll(RegExp(r'Plot\s+[^,]+,?\s*'), '')
        .replaceAll(RegExp(r'Building\s+[^,]+,?\s*'), '')
        .replaceAll(RegExp(r'Block\s+[^,]+,?\s*'), '')
        .replaceAll(RegExp(r'\d{6}'), '')
        .replaceAll(RegExp(r',\s*,'), ',')
        .replaceAll(RegExp(r'^,\s*'), '')
        .replaceAll(RegExp(r',\s*$'), '')
        .trim();

    List<String> parts = simplified.split(',');
    if (parts.length > 3) {
      parts = parts.take(3).toList();
    }

    return parts.join(', ');
  }

  Future<DistanceInfo?> getDistanceMatrix(
    String origin,
    String destination,
  ) async {
    if (origin.trim().isEmpty || destination.trim().isEmpty) return null;

    final cachedDistance = await _cacheService.getCachedDistanceMatrix(
      origin,
      destination,
    );
    if (cachedDistance != null) {
      debugPrint('🎯 Using cached distance info for: $origin -> $destination');
      return cachedDistance;
    }

    try {
      final url = Uri.parse(
        '$_baseUrl/distancematrix/json?origins=${Uri.encodeComponent(origin)}&destinations=${Uri.encodeComponent(destination)}&key=$_apiKey&units=metric',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'OK' &&
            data['rows'].isNotEmpty &&
            data['rows'][0]['elements'].isNotEmpty) {
          final element = data['rows'][0]['elements'][0];

          if (element['status'] == 'OK') {
            final distanceInfo = DistanceInfo(
              distance: element['distance']['text'],
              duration: element['duration']['text'],
              distanceValue: element['distance']['value'],
              durationValue: element['duration']['value'],
            );

            await _cacheService.cacheDistanceMatrix(
              origin,
              destination,
              distanceInfo,
            );
            debugPrint('💾 Cached distance info for: $origin -> $destination');

            return distanceInfo;
          }
        }
      }

      debugPrint('❌ Distance matrix failed: ${response.body}');
      return null;
    } catch (e) {
      debugPrint('❌ Distance matrix error: $e');
      return null;
    }
  }

  /// Fetches decoded polyline coordinates for [origin] -> [destination] using
  /// the Directions web service. Returns null on failure.
  Future<List<LatLng>?> getRoutePoints(
    LatLng origin,
    LatLng destination,
  ) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/directions/json?'
        'origin=${origin.latitude},${origin.longitude}&'
        'destination=${destination.latitude},${destination.longitude}&'
        'key=$_apiKey',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'OK' &&
            data['routes'] is List &&
            (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];
          final polylinePoints = route['overview_polyline']['points'] as String;
          final coordinates = _decodePolyline(polylinePoints);
          if (coordinates.length >= 2) {
            return coordinates;
          }
        }
      }

      debugPrint('❌ Directions API failed: ${response.body}');
      return null;
    } catch (e) {
      debugPrint('❌ Directions API error: $e');
      return null;
    }
  }

  Future<Polyline?> getDirectionsRoute(
    LocationSuggestion origin,
    LocationSuggestion destination,
  ) async {
    if (origin.latitude == null ||
        origin.longitude == null ||
        destination.latitude == null ||
        destination.longitude == null) {
      return null;
    }

    final coordinates = await getRoutePoints(
      LatLng(origin.latitude!, origin.longitude!),
      LatLng(destination.latitude!, destination.longitude!),
    );
    if (coordinates == null) return null;

    return Polyline(
      polylineId: const PolylineId('route'),
      points: coordinates,
      color: const Color(0xFF4285F4),
      width: 5,
      patterns: [],
    );
  }

  /// Resolves a short, human-readable address for [location] using the
  /// Geocoding web service. Returns null on any failure.
  Future<String?> reverseGeocode(LatLng location) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/geocode/json?latlng=${location.latitude},${location.longitude}&key=$_apiKey',
      );
      final response = await http.get(url);
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body);
      if (data['status'] != 'OK' || (data['results'] as List).isEmpty) {
        return null;
      }
      final first = data['results'][0];
      return _extractSimplifiedAddress(
        first['address_components'] as List<dynamic>,
        first['formatted_address'] as String,
      );
    } catch (e) {
      debugPrint('Reverse geocode error: $e');
      return null;
    }
  }

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> coordinates = [];
    int index = 0;
    int len = encoded.length;
    int lat = 0;
    int lng = 0;

    while (index < len) {
      int b;
      int shift = 0;
      int result = 0;

      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);

      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;

      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);

      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      coordinates.add(LatLng(lat / 1E5, lng / 1E5));
    }

    return coordinates;
  }

  List<LocationSuggestion> searchLocationsWithDebounce(
    String query,
    Function(List<LocationSuggestion>) onResults,
  ) {
    _debounceTimer?.cancel();

    if (query.trim().isEmpty) {
      onResults([]);
      return [];
    }

    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      final results = await searchLocations(query);
      onResults(results);
    });

    return [];
  }

  Future<List<LocationSuggestion>?> getCachedLocationSuggestions(
    String query,
  ) async {
    return await _cacheService.getCachedLocationSuggestions(query);
  }

  void dispose() {
    _debounceTimer?.cancel();
  }
}
