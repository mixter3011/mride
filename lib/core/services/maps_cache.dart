import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapCacheService {
  static const String _mapStyleKey = 'cached_map_style';
  static const String _cameraPositionKey = 'cached_camera_position';
  static const String _markersKey = 'cached_markers';
  static const Duration _cacheValidDuration = Duration(hours: 6);

  Future<String?> getCachedMapStyle() async {
    try {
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
    } catch (e) {}
  }

  Future<CameraPosition?> getCachedCameraPosition() async {
    try {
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
    } catch (e) {}
  }

  Future<Set<Marker>?> getCachedMarkers() async {
    try {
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
    } catch (e) {}
  }

  Future<void> clearMapCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_mapStyleKey);
      await prefs.remove(_cameraPositionKey);
      await prefs.remove(_markersKey);
    } catch (e) {}
  }
}
