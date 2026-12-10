import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import 'package:mride/core/services/location_cache.dart';
import 'package:mride/features/location_search/domain/place_item.dart';

/// Generates an RFC 4122 v4 session token for Google Places Autocomplete
/// billing sessions without adding a third-party UUID package.
String generatePlacesSessionToken([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  String hex(int start, int end) => bytes
      .sublist(start, end)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

class GoogleMapsLocationService {
  static const String _baseUrl = 'https://maps.googleapis.com/maps/api';
  static const String _placesV1Url = 'https://places.googleapis.com/v1';
  static const LatLng _ncrBiasCenter = LatLng(28.4089, 77.3178);
  static String get _apiKey =>
      dotenv.isInitialized ? (dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '') : '';

  final LocationCacheService _cacheService = LocationCacheService();
  Timer? _debounceTimer;
  http.Client? _activeAutocompleteClient;

  /// Cancels any in-flight Places Autocomplete HTTP request.
  void cancelInFlightAutocomplete() {
    _activeAutocompleteClient?.close();
    _activeAutocompleteClient = null;
  }

  /// Queries Google Places Autocomplete (New) biased to Faridabad/NCR using
  /// [sessionToken]. Falls back to legacy Autocomplete if Places (New) is not
  /// enabled on the project key. Never calls Place Details for predictions.
  Future<List<PlaceItem>> autocompletePlaces(
    String query, {
    required String sessionToken,
    LatLng? biasCenter,
    http.Client? httpClient,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final center = biasCenter ?? _ncrBiasCenter;
    final ownedClient = httpClient == null;
    if (ownedClient) {
      cancelInFlightAutocomplete();
    }
    final client = httpClient ?? (_activeAutocompleteClient = http.Client());

    try {
      final newUri = Uri.parse('$_placesV1Url/places:autocomplete');
      final response = await client.post(
        newUri,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': _apiKey,
          'X-Goog-FieldMask':
              'suggestions.placePrediction.placeId,'
              'suggestions.placePrediction.text.text,'
              'suggestions.placePrediction.structuredFormat.mainText.text,'
              'suggestions.placePrediction.structuredFormat.secondaryText.text',
        },
        body: jsonEncode({
          'input': trimmed,
          'sessionToken': sessionToken,
          'includedRegionCodes': ['in'],
          'locationBias': {
            'circle': {
              'center': {
                'latitude': center.latitude,
                'longitude': center.longitude,
              },
              'radius': 35000.0,
            },
          },
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final suggestions = data['suggestions'] as List<dynamic>? ?? const [];
        return suggestions
            .whereType<Map<String, dynamic>>()
            .map((entry) => entry['placePrediction'])
            .whereType<Map<String, dynamic>>()
            .map((pred) {
              final placeId = (pred['placeId'] as String?) ?? '';
              final structured =
                  pred['structuredFormat'] as Map<String, dynamic>?;
              final mainText =
                  ((structured?['mainText'] as Map<String, dynamic>?)?['text']
                      as String?) ??
                  ((pred['text'] as Map<String, dynamic>?)?['text']
                      as String?) ??
                  '';
              final secondaryText =
                  ((structured?['secondaryText']
                          as Map<String, dynamic>?)?['text']
                      as String?) ??
                  '';
              final fullText =
                  ((pred['text'] as Map<String, dynamic>?)?['text']
                      as String?) ??
                  [
                    mainText,
                    secondaryText,
                  ].where((s) => s.isNotEmpty).join(', ');
              return PlaceItem(
                placeId: placeId,
                label: mainText,
                address: fullText,
                source: PlaceSource.autocomplete,
              );
            })
            .where((p) => (p.placeId ?? '').isNotEmpty && p.label.isNotEmpty)
            .toList(growable: false);
      }

      if (response.statusCode == 403 || response.statusCode == 404) {
        return _autocompleteLegacy(
          trimmed,
          sessionToken: sessionToken,
          center: center,
          client: client,
        );
      }

      throw Exception('Places autocomplete failed (${response.statusCode})');
    } finally {
      if (ownedClient && identical(_activeAutocompleteClient, client)) {
        client.close();
        _activeAutocompleteClient = null;
      }
    }
  }

  Future<List<PlaceItem>> _autocompleteLegacy(
    String query, {
    required String sessionToken,
    required LatLng center,
    required http.Client client,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/place/autocomplete/json'
      '?input=${Uri.encodeComponent(query)}'
      '&sessiontoken=${Uri.encodeComponent(sessionToken)}'
      '&location=${center.latitude},${center.longitude}'
      '&radius=35000'
      '&components=country:in'
      '&key=$_apiKey',
    );
    final response = await client.get(uri);
    if (response.statusCode != 200) {
      throw Exception('Legacy autocomplete failed (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final status = data['status'] as String? ?? '';
    if (status == 'ZERO_RESULTS') return const [];
    if (status != 'OK') {
      throw Exception('Legacy autocomplete status: $status');
    }

    final predictions = data['predictions'] as List<dynamic>? ?? const [];
    return predictions
        .whereType<Map<String, dynamic>>()
        .map((pred) {
          final formatting =
              pred['structured_formatting'] as Map<String, dynamic>?;
          final mainText =
              (formatting?['main_text'] as String?) ??
              (pred['description'] as String?) ??
              '';
          final description = (pred['description'] as String?) ?? mainText;
          return PlaceItem(
            placeId: (pred['place_id'] as String?) ?? '',
            label: mainText,
            address: description,
            source: PlaceSource.autocomplete,
          );
        })
        .where((p) => (p.placeId ?? '').isNotEmpty && p.label.isNotEmpty)
        .toList(growable: false);
  }

  /// Fetches Place Details (coordinates + formatted address) ONLY when the user
  /// selects a prediction, completing the Places billing session.
  Future<PlaceItem?> fetchPlaceDetails(
    String placeId, {
    required String sessionToken,
    String? fallbackLabel,
    String? fallbackAddress,
    http.Client? httpClient,
  }) async {
    final client = httpClient ?? http.Client();
    try {
      final uri = Uri.parse(
        '$_placesV1Url/places/${Uri.encodeComponent(placeId)}'
        '?sessionToken=${Uri.encodeComponent(sessionToken)}',
      );
      final response = await client.get(
        uri,
        headers: {
          'X-Goog-Api-Key': _apiKey,
          'X-Goog-FieldMask': 'id,displayName,formattedAddress,location',
        },
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final loc = data['location'] as Map<String, dynamic>?;
        final lat = (loc?['latitude'] as num?)?.toDouble();
        final lng = (loc?['longitude'] as num?)?.toDouble();
        final displayName =
            ((data['displayName'] as Map<String, dynamic>?)?['text']
                as String?) ??
            fallbackLabel ??
            '';
        final formatted =
            (data['formattedAddress'] as String?) ?? fallbackAddress ?? '';
        return PlaceItem(
          placeId: placeId,
          label: displayName.isNotEmpty ? displayName : formatted,
          address: formatted.isNotEmpty ? formatted : displayName,
          latitude: lat,
          longitude: lng,
          source: PlaceSource.autocomplete,
        );
      }

      if (response.statusCode == 403 || response.statusCode == 404) {
        final legacyUri = Uri.parse(
          '$_baseUrl/place/details/json'
          '?place_id=${Uri.encodeComponent(placeId)}'
          '&sessiontoken=${Uri.encodeComponent(sessionToken)}'
          '&fields=geometry,formatted_address,name'
          '&key=$_apiKey',
        );
        final legacyResp = await client.get(legacyUri);
        if (legacyResp.statusCode == 200) {
          final data = jsonDecode(legacyResp.body) as Map<String, dynamic>;
          if (data['status'] == 'OK' &&
              data['result'] is Map<String, dynamic>) {
            final result = data['result'] as Map<String, dynamic>;
            final loc =
                (result['geometry'] as Map<String, dynamic>?)?['location']
                    as Map<String, dynamic>?;
            final name = (result['name'] as String?) ?? fallbackLabel ?? '';
            final formatted =
                (result['formatted_address'] as String?) ??
                fallbackAddress ??
                '';
            return PlaceItem(
              placeId: placeId,
              label: name.isNotEmpty ? name : formatted,
              address: formatted.isNotEmpty ? formatted : name,
              latitude: (loc?['lat'] as num?)?.toDouble(),
              longitude: (loc?['lng'] as num?)?.toDouble(),
              source: PlaceSource.autocomplete,
            );
          }
        }
      }
      return null;
    } catch (e) {
      debugPrint('Place details error: $e');
      return null;
    } finally {
      if (httpClient == null) {
        client.close();
      }
    }
  }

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
    cancelInFlightAutocomplete();
  }
}
