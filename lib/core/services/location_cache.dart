import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class LocationCacheService {
  static const String _locationSearchKey = 'cached_location_searches';
  static const String _distanceMatrixKey = 'cached_distance_matrix';
  static const String _lastCacheTimeKey = 'location_cache_time';
  static const Duration _cacheValidDuration = Duration(days: 7);

  Future<bool> _isCacheValid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastCacheTime = prefs.getInt(_lastCacheTimeKey);

      if (lastCacheTime == null) return false;

      final cacheTime = DateTime.fromMillisecondsSinceEpoch(lastCacheTime);
      final now = DateTime.now();

      return now.difference(cacheTime) < _cacheValidDuration;
    } catch (e) {
      return false;
    }
  }

  Future<void> _updateCacheTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _lastCacheTimeKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (e) {}
  }

  Future<List<LocationSuggestion>?> getCachedLocationSuggestions(
    String query,
  ) async {
    try {
      if (!await _isCacheValid()) return null;

      final prefs = await SharedPreferences.getInstance();
      final cacheJson = prefs.getString(_locationSearchKey);

      if (cacheJson == null) return null;

      final cacheData = jsonDecode(cacheJson) as Map<String, dynamic>;
      final normalizedQuery = query.toLowerCase().trim();

      if (cacheData.containsKey(normalizedQuery)) {
        final suggestions = (cacheData[normalizedQuery] as List)
            .map((item) => LocationSuggestion.fromJson(item))
            .toList();
        return suggestions;
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  Future<void> cacheLocationSuggestions(
    String query,
    List<LocationSuggestion> suggestions,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheJson = prefs.getString(_locationSearchKey);

      Map<String, dynamic> cacheData = {};
      if (cacheJson != null) {
        cacheData = jsonDecode(cacheJson) as Map<String, dynamic>;
      }

      final normalizedQuery = query.toLowerCase().trim();
      cacheData[normalizedQuery] = suggestions.map((s) => s.toJson()).toList();

      await prefs.setString(_locationSearchKey, jsonEncode(cacheData));
      await _updateCacheTime();
    } catch (e) {}
  }

  Future<DistanceInfo?> getCachedDistanceMatrix(
    String origin,
    String destination,
  ) async {
    try {
      if (!await _isCacheValid()) return null;

      final prefs = await SharedPreferences.getInstance();
      final cacheJson = prefs.getString(_distanceMatrixKey);

      if (cacheJson == null) return null;

      final cacheData = jsonDecode(cacheJson) as Map<String, dynamic>;
      final key =
          '${origin.toLowerCase().trim()}_${destination.toLowerCase().trim()}';

      if (cacheData.containsKey(key)) {
        return DistanceInfo.fromJson(cacheData[key]);
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  Future<void> cacheDistanceMatrix(
    String origin,
    String destination,
    DistanceInfo distanceInfo,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheJson = prefs.getString(_distanceMatrixKey);

      Map<String, dynamic> cacheData = {};
      if (cacheJson != null) {
        cacheData = jsonDecode(cacheJson) as Map<String, dynamic>;
      }

      final key =
          '${origin.toLowerCase().trim()}_${destination.toLowerCase().trim()}';
      cacheData[key] = distanceInfo.toJson();

      await prefs.setString(_distanceMatrixKey, jsonEncode(cacheData));
      await _updateCacheTime();
    } catch (e) {}
  }

  Future<void> clearLocationCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_locationSearchKey);
      await prefs.remove(_distanceMatrixKey);
      await prefs.remove(_lastCacheTimeKey);
    } catch (e) {}
  }
}

class LocationSuggestion {
  final String placeId;
  final String description;
  final String mainText;
  final String secondaryText;
  final double? latitude;
  final double? longitude;

  LocationSuggestion({
    required this.placeId,
    required this.description,
    required this.mainText,
    required this.secondaryText,
    this.latitude,
    this.longitude,
  });

  factory LocationSuggestion.fromJson(Map<String, dynamic> json) {
    return LocationSuggestion(
      placeId: json['place_id'],
      description: json['description'],
      mainText: json['main_text'],
      secondaryText: json['secondary_text'],
      latitude: json['latitude']?.toDouble(),
      longitude: json['longitude']?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'place_id': placeId,
      'description': description,
      'main_text': mainText,
      'secondary_text': secondaryText,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}

class DistanceInfo {
  final String distance;
  final String duration;
  final int distanceValue;
  final int durationValue;

  DistanceInfo({
    required this.distance,
    required this.duration,
    required this.distanceValue,
    required this.durationValue,
  });

  factory DistanceInfo.fromJson(Map<String, dynamic> json) {
    return DistanceInfo(
      distance: json['distance'],
      duration: json['duration'],
      distanceValue: json['distance_value'],
      durationValue: json['duration_value'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'distance': distance,
      'duration': duration,
      'distance_value': distanceValue,
      'duration_value': durationValue,
    };
  }
}
