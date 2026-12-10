import 'package:google_maps_flutter/google_maps_flutter.dart';

typedef RoutePointsFetcher =
    Future<List<LatLng>?> Function(LatLng origin, LatLng destination);

/// Result of a cached route lookup.
class RoutePolylineResult {
  const RoutePolylineResult({required this.points, required this.isFallback});

  final List<LatLng> points;
  final bool isFallback;
}

/// In-memory per-origin/destination route cache with in-flight deduplication
/// and straight-line fallback on failure.
class RoutePolylineCache {
  RoutePolylineCache({required RoutePointsFetcher fetcher})
    : _fetcher = fetcher;

  final RoutePointsFetcher _fetcher;
  final Map<String, List<LatLng>> _cache = {};
  final Map<String, Future<RoutePolylineResult>> _inFlight = {};

  static String cacheKey(LatLng origin, LatLng destination) {
    return '${origin.latitude.toStringAsFixed(5)},'
        '${origin.longitude.toStringAsFixed(5)}->'
        '${destination.latitude.toStringAsFixed(5)},'
        '${destination.longitude.toStringAsFixed(5)}';
  }

  bool hasCached(LatLng origin, LatLng destination) =>
      _cache.containsKey(cacheKey(origin, destination));

  Future<RoutePolylineResult> getRoute(LatLng origin, LatLng destination) {
    final key = cacheKey(origin, destination);
    final cached = _cache[key];
    if (cached != null) {
      return Future.value(
        RoutePolylineResult(points: cached, isFallback: false),
      );
    }

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _resolve(key, origin, destination);
    _inFlight[key] = future;
    return future;
  }

  Future<RoutePolylineResult> _resolve(
    String key,
    LatLng origin,
    LatLng destination,
  ) async {
    try {
      final points = await _fetcher(origin, destination);
      if (points != null && points.length >= 2) {
        final immutable = List<LatLng>.unmodifiable(points);
        _cache[key] = immutable;
        return RoutePolylineResult(points: immutable, isFallback: false);
      }
    } catch (_) {
      // Fall back to a straight line below.
    } finally {
      _inFlight.remove(key);
    }

    return RoutePolylineResult(
      points: List<LatLng>.unmodifiable([origin, destination]),
      isFallback: true,
    );
  }

  void clear() {
    _cache.clear();
    _inFlight.clear();
  }
}
