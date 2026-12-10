import 'package:dio/dio.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/location_search/domain/place_item.dart';

abstract class PlacesRepository {
  Future<List<PlaceItem>> getSavedPlaces();
  Future<List<PlaceItem>> getRecentPlaces({int limit = 10});
  Future<PlaceItem?> getCampusPlace();
}

class PlacesRepositoryImpl implements PlacesRepository {
  PlacesRepositoryImpl(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PlaceItem>> getSavedPlaces() async {
    final response = await _dioClient.get('/places/saved');
    final data = response.data is Map<String, dynamic>
        ? response.data['data'] as List<dynamic>? ?? const []
        : const <dynamic>[];

    return data
        .whereType<Map<String, dynamic>>()
        .map(
          (json) => PlaceItem(
            id: json['id']?.toString(),
            label: (json['label'] as String?) ?? '',
            address: (json['address'] as String?) ?? '',
            latitude: (json['latitude'] as num?)?.toDouble(),
            longitude: (json['longitude'] as num?)?.toDouble(),
            source: PlaceSource.saved,
          ),
        )
        .where((p) => p.address.isNotEmpty || p.label.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<List<PlaceItem>> getRecentPlaces({int limit = 10}) async {
    final response = await _dioClient.get(
      '/places/recent',
      queryParameters: {'limit': limit.clamp(1, 20)},
    );
    final data = response.data is Map<String, dynamic>
        ? response.data['data'] as List<dynamic>? ?? const []
        : const <dynamic>[];

    return data
        .whereType<Map<String, dynamic>>()
        .map((json) {
          final address = (json['address'] as String?) ?? '';
          final firstSegment = address.split(',').first.trim();
          return PlaceItem(
            label: firstSegment.isNotEmpty ? firstSegment : address,
            address: address,
            latitude: (json['latitude'] as num?)?.toDouble(),
            longitude: (json['longitude'] as num?)?.toDouble(),
            source: PlaceSource.recent,
          );
        })
        .where((p) => p.address.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<PlaceItem?> getCampusPlace() async {
    try {
      final response = await _dioClient.get('/places/campus');
      final data = response.data is Map<String, dynamic>
          ? response.data['data'] as Map<String, dynamic>?
          : null;
      if (data == null) return null;
      final address = (data['address'] as String?) ?? '';
      if (address.isEmpty) return null;
      return PlaceItem(
        label: 'Campus',
        address: address,
        latitude: (data['latitude'] as num?)?.toDouble(),
        longitude: (data['longitude'] as num?)?.toDouble(),
        source: PlaceSource.campus,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      rethrow;
    }
  }
}
