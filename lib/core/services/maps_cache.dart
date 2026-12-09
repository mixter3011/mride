import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapCacheService {
  static const String _mapStyleKey = 'cached_map_style';
  static const String _cameraPositionKey = 'cached_camera_position';
  static const String _markersKey = 'cached_markers';
  static const String _lastCacheTimeKey = 'last_cache_time';
  static const Duration _cacheValidDuration = Duration(hours: 6);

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

  Future<String?> getCachedMapStyle() async {
    try {
      if (!await _isCacheValid()) return null;

      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_mapStyleKey);
    } catch (e) {
      return null;
    }
  }

  Future<void> cacheMapStyle(String mapStyle) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_mapStyleKey, mapStyle);
      await _updateCacheTime();
    } catch (e) {}
  }

  Future<CameraPosition?> getCachedCameraPosition() async {
    try {
      if (!await _isCacheValid()) return null;

      final prefs = await SharedPreferences.getInstance();
      final cameraJson = prefs.getString(_cameraPositionKey);

      if (cameraJson == null) return null;

      final cameraData = jsonDecode(cameraJson);
      return CameraPosition(
        target: LatLng(
          cameraData['target']['latitude'],
          cameraData['target']['longitude'],
        ),
        zoom: cameraData['zoom'],
        bearing: cameraData['bearing'] ?? 0.0,
        tilt: cameraData['tilt'] ?? 0.0,
      );
    } catch (e) {
      return null;
    }
  }

  Future<void> cacheCameraPosition(CameraPosition position) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cameraData = {
        'target': {
          'latitude': position.target.latitude,
          'longitude': position.target.longitude,
        },
        'zoom': position.zoom,
        'bearing': position.bearing,
        'tilt': position.tilt,
      };

      await prefs.setString(_cameraPositionKey, jsonEncode(cameraData));
      await _updateCacheTime();
    } catch (e) {}
  }

  Future<Set<Marker>?> getCachedMarkers() async {
    try {
      if (!await _isCacheValid()) return null;

      final prefs = await SharedPreferences.getInstance();
      final markersJson = prefs.getString(_markersKey);

      if (markersJson == null) return null;

      final markersList = jsonDecode(markersJson) as List;
      final markers = <Marker>{};

      for (final markerData in markersList) {
        markers.add(
          Marker(
            markerId: MarkerId(markerData['markerId']),
            position: LatLng(
              markerData['position']['latitude'],
              markerData['position']['longitude'],
            ),
            infoWindow: InfoWindow(
              title: markerData['infoWindow']['title'],
              snippet: markerData['infoWindow']['snippet'],
            ),
          ),
        );
      }

      return markers;
    } catch (e) {
      return null;
    }
  }

  Future<void> cacheMarkers(Set<Marker> markers) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final markersList = markers
          .map(
            (marker) => {
              'markerId': marker.markerId.value,
              'position': {
                'latitude': marker.position.latitude,
                'longitude': marker.position.longitude,
              },
              'infoWindow': {
                'title': marker.infoWindow.title,
                'snippet': marker.infoWindow.snippet,
              },
            },
          )
          .toList();

      await prefs.setString(_markersKey, jsonEncode(markersList));
      await _updateCacheTime();
    } catch (e) {}
  }

  Future<void> clearMapCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_mapStyleKey);
      await prefs.remove(_cameraPositionKey);
      await prefs.remove(_markersKey);
      await prefs.remove(_lastCacheTimeKey);
    } catch (e) {}
  }
}
