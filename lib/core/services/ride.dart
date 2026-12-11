import 'package:dio/dio.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/injection.dart';

import '../utils/ride_filter.dart';

class RideApiException implements Exception {
  const RideApiException({
    required this.message,
    this.code,
    this.statusCode,
    this.isOffline = false,
  });

  final String message;
  final String? code;
  final int? statusCode;
  final bool isOffline;

  @override
  String toString() => message;
}

class RideService {
  RideService({DioClient? dioClient}) : _dioClient = dioClient;

  DioClient? _dioClient;
  DioClient get _client => _dioClient ??= getIt<DioClient>();

  RideApiException _mapDioError(Object error, String fallbackMessage) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return const RideApiException(
          message: 'You are offline. Reconnect to book or message.',
          isOffline: true,
        );
      }
      final status = error.response?.statusCode;
      final body = error.response?.data;
      String? code;
      String? serverMsg;
      if (body is Map<String, dynamic>) {
        final err = body['error'];
        if (err is Map<String, dynamic>) {
          code = err['code'] as String?;
          serverMsg = err['message'] as String?;
        } else if (err is String) {
          serverMsg = err;
        }
        code ??= body['code'] as String?;
        serverMsg ??= body['message'] as String?;
      }
      return RideApiException(
        message: serverMsg ?? fallbackMessage,
        code: code,
        statusCode: status,
      );
    }
    if (error is RideApiException) return error;
    final lower = error.toString().toLowerCase();
    if (lower.contains('socketexception') ||
        lower.contains('connection') ||
        lower.contains('offline')) {
      return const RideApiException(
        message: 'You are offline. Reconnect to book or message.',
        isOffline: true,
      );
    }
    return RideApiException(message: fallbackMessage);
  }

  Future<bool> createRide({
    required String carNumber,
    required String carModel,
    required int passengerCount,
    required double price,
    required String fromLocation,
    required String toLocation,
    required DateTime departureTime,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _client.post(
        '/ride/create',
        data: {
          'car_number': carNumber,
          'car_model': carModel,
          'passenger_count': passengerCount,
          'price': price,
          'from_location': fromLocation,
          'to_location': toLocation,
          'departure_time': departureTime.toUtc().toIso8601String(),
        },
        options: idempotencyKey == null
            ? null
            : Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      throw _mapDioError(e, 'Could not create this ride right now.');
    }
  }

  Future<bool> joinRide(int rideId, {String? idempotencyKey}) async {
    try {
      final response = await _client.post(
        '/ride/$rideId/join',
        options: idempotencyKey == null
            ? null
            : Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      throw _mapDioError(e, 'Could not join this ride.');
    }
  }

  Future<List<RideData>> getMyRides() async {
    try {
      final response = await _client.get('/rides/my');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final List<dynamic> ridesJson = response.data['data'] ?? [];
        final rides = ridesJson.map((json) => RideData.fromJson(json)).toList();

        final now = DateTime.now();
        return rides.where((rideData) {
          final ride = rideData.ride;
          final isActive = ride.status == 'active' || ride.status == 'started';
          final isFuture = ride.departureTime.isAfter(
            now.subtract(const Duration(hours: 2)),
          );
          return isActive && isFuture;
        }).toList();
      } else {
        throw Exception('Failed to fetch my rides: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to fetch my rides: $e');
    }
  }

  Future<NearbyRidesResponse> getNearbyRides({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    required double radius,
    String? currentUserId,
  }) async {
    try {
      final response = await _client.dio.request(
        '/rides/nearby',
        options: Options(
          method: 'GET',
          headers: {'Content-Type': 'application/json'},
        ),
        data: {
          'fromLat': fromLat,
          'fromLng': fromLng,
          'toLat': toLat,
          'toLng': toLng,
          'radius': radius,
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        Map<String, dynamic> filteredResponse = response.data;

        if (currentUserId != null) {
          filteredResponse = RideFilterUtil.filterNearbyRides(
            response.data,
            currentUserId,
          );
        }

        final nearbyResponse = NearbyRidesResponse.fromJson(filteredResponse);

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);

        final filteredRides = nearbyResponse.data.where((rideData) {
          final ride = rideData.ride;

          final isActiveStatus = ride.status == 'active';

          final rideDate = DateTime(
            ride.departureTime.year,
            ride.departureTime.month,
            ride.departureTime.day,
          );
          final isValidDate =
              rideDate.isAtSameMomentAs(today) || rideDate.isAfter(today);

          final isFutureOrRecent = ride.departureTime.isAfter(
            now.subtract(const Duration(hours: 24)),
          );

          return isActiveStatus && isValidDate && isFutureOrRecent;
        }).toList();

        return NearbyRidesResponse(
          message: nearbyResponse.message,
          data: filteredRides,
        );
      } else {
        throw Exception('Failed to fetch nearby rides: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to fetch nearby rides: $e');
    }
  }

  Future<List<RideData>> searchRidesByText({
    required String from,
    required String to,
    String? currentUserId,
  }) async {
    try {
      final response = await _client.get(
        '/rides/search',
        queryParameters: {'from': from, 'to': to},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        Map<String, dynamic> filteredResponse = response.data;

        if (currentUserId != null) {
          filteredResponse = RideFilterUtil.filterNearbyRides(
            response.data,
            currentUserId,
          );
        }

        final rides = (filteredResponse['data'] as List<dynamic>)
            .map((json) => RideData.fromJson(json))
            .toList();

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);

        return rides.where((rideData) {
          final ride = rideData.ride;
          final isActiveStatus = ride.status == 'active';

          final rideDate = DateTime(
            ride.departureTime.year,
            ride.departureTime.month,
            ride.departureTime.day,
          );
          final isValidDate =
              rideDate.isAtSameMomentAs(today) || rideDate.isAfter(today);

          final isFutureOrRecent = ride.departureTime.isAfter(
            now.subtract(const Duration(hours: 24)),
          );

          return isActiveStatus && isValidDate && isFutureOrRecent;
        }).toList();
      } else {
        throw Exception('Failed to search rides: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to search rides: $e');
    }
  }

  Future<List<RideData>> searchRides({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    double radius = 5.0,
    String? currentUserId,
  }) async {
    try {
      final response = await _client.get(
        '/rides/search',
        queryParameters: {
          'from_lat': fromLat,
          'from_lng': fromLng,
          'to_lat': toLat,
          'to_lng': toLng,
          'radius': radius,
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final List<dynamic> ridesJson = response.data['data'] ?? [];

        Map<String, dynamic> filteredResponse = response.data;
        if (currentUserId != null) {
          filteredResponse = RideFilterUtil.filterNearbyRides(
            response.data,
            currentUserId,
          );
        }

        final rides = (filteredResponse['data'] as List<dynamic>)
            .map((json) => RideData.fromJson(json))
            .toList();

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);

        return rides.where((rideData) {
          final ride = rideData.ride;
          final isActiveStatus = ride.status == 'active';

          final rideDate = DateTime(
            ride.departureTime.year,
            ride.departureTime.month,
            ride.departureTime.day,
          );
          final isValidDate =
              rideDate.isAtSameMomentAs(today) || rideDate.isAfter(today);

          final isFutureOrRecent = ride.departureTime.isAfter(
            now.subtract(const Duration(hours: 24)),
          );

          return isActiveStatus && isValidDate && isFutureOrRecent;
        }).toList();
      } else {
        throw Exception('Failed to search rides: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to search rides: $e');
    }
  }

  Future<bool> leaveRide(int rideId, {String? idempotencyKey}) async {
    try {
      final response = await _client.delete(
        '/ride/$rideId/leave',
        options: idempotencyKey == null
            ? null
            : Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      throw _mapDioError(e, 'Could not leave this ride.');
    }
  }

  /// Cancels/deletes a ride owned by the driver (`DELETE /ride/{id}/delete`).
  Future<bool> deleteRide(int rideId) async {
    try {
      final response = await _client.delete('/ride/$rideId/delete');
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      throw _mapDioError(e, 'Could not cancel this ride.');
    }
  }

  Future<bool> startRide(int rideId) async {
    try {
      final response = await _client.post('/ride/$rideId/start');
      return response.statusCode == 200;
    } catch (e) {
      throw _mapDioError(e, 'Could not start this ride.');
    }
  }

  Future<bool> completeRide(int rideId) async {
    try {
      final response = await _client.post('/ride/$rideId/complete');
      return response.statusCode == 200;
    } catch (e) {
      throw _mapDioError(e, 'Could not complete this ride.');
    }
  }

  /// Reads the driver verification summary for an active joined passenger.
  /// Returns null when unavailable/404.
  Future<DriverVerificationSummary?> getDriverVerification(int rideId) async {
    try {
      final response = await _client.get('/rides/$rideId/driver-verification');
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        final data = response.data['data'];
        if (data is Map<String, dynamic>) {
          return DriverVerificationSummary.fromJson(data);
        }
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 || e.response?.statusCode == 400) {
        return null;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Resolves a ride by ID from the documented list endpoints (`/rides/my`,
  /// `/rides/active`, `/rides/all`) because `GET /ride/{id}` is not registered
  /// in the backend router (see contract-changes.md T22). Returns null when
  /// the ride is missing or inaccessible.
  Future<RideData?> findRideById(int rideId) async {
    for (final path in const ['/rides/my', '/rides/active', '/rides/all']) {
      try {
        final response = await _client.get(path);
        if (response.statusCode == 200 &&
            response.data is Map<String, dynamic>) {
          final rawList = response.data['data'] as List<dynamic>? ?? const [];
          for (final item in rawList.whereType<Map<String, dynamic>>()) {
            final parsed = RideData.fromJson(item);
            if (parsed.ride.id == rideId) return parsed;
          }
        }
      } catch (e) {
        final mapped = _mapDioError(e, 'Could not load ride.');
        if (mapped.isOffline) throw mapped;
      }
    }
    return null;
  }

  Future<RideHistoryPage> getRideHistory({
    required String role,
    String? status,
    String? cursor,
    int limit = 20,
  }) async {
    try {
      final query = <String, dynamic>{
        'role': role,
        'limit': limit,
        if (status != null && status.isNotEmpty) 'status': status,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      };
      final response = await _client.get(
        '/rides/history',
        queryParameters: query,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data['data'] as Map<String, dynamic>? ?? {};
        return RideHistoryPage.fromJson(data);
      }
      throw Exception('Failed to fetch ride history: ${response.statusCode}');
    } catch (e) {
      throw Exception('Failed to fetch ride history: $e');
    }
  }
}

class RideHistoryPage {
  final List<RideHistoryItem> rides;
  final String nextCursor;

  const RideHistoryPage({required this.rides, required this.nextCursor});

  bool get hasMore => nextCursor.isNotEmpty;

  factory RideHistoryPage.fromJson(Map<String, dynamic> json) {
    final rawRides = json['rides'] as List<dynamic>? ?? const [];
    return RideHistoryPage(
      rides: rawRides
          .whereType<Map<String, dynamic>>()
          .map(RideHistoryItem.fromJson)
          .toList(growable: false),
      nextCursor: (json['next_cursor'] as String?) ?? '',
    );
  }
}

class RideHistoryItem {
  final int id;
  final String fromLocation;
  final String toLocation;
  final DateTime departureTime;
  final String status;

  const RideHistoryItem({
    required this.id,
    required this.fromLocation,
    required this.toLocation,
    required this.departureTime,
    required this.status,
  });

  factory RideHistoryItem.fromJson(Map<String, dynamic> json) {
    return RideHistoryItem(
      id: (json['id'] as num).toInt(),
      fromLocation: (json['from_location'] as String?) ?? '',
      toLocation: (json['to_location'] as String?) ?? '',
      departureTime: DateTime.parse(json['departure_time'] as String).toLocal(),
      status: (json['status'] as String?) ?? 'expired',
    );
  }
}

class NearbyRidesResponse {
  final String message;
  final List<RideData> data;

  NearbyRidesResponse({required this.message, required this.data});

  factory NearbyRidesResponse.fromJson(Map<String, dynamic> json) {
    return NearbyRidesResponse(
      message: json['message'] ?? '',
      data:
          (json['data'] as List<dynamic>?)
              ?.map((item) => RideData.fromJson(item))
              .toList() ??
          [],
    );
  }
}

class DriverVerificationSummary {
  const DriverVerificationSummary({
    required this.verified,
    this.vehicleModel,
    this.maskedPlate,
    this.licenceExpiresOn,
    this.registrationExpiresOn,
    this.insuranceExpiresOn,
  });

  final bool verified;
  final String? vehicleModel;
  final String? maskedPlate;
  final String? licenceExpiresOn;
  final String? registrationExpiresOn;
  final String? insuranceExpiresOn;

  factory DriverVerificationSummary.fromJson(Map<String, dynamic> json) {
    return DriverVerificationSummary(
      verified: json['verified'] == true,
      vehicleModel: json['vehicle_model'] as String?,
      maskedPlate: json['masked_plate'] as String?,
      licenceExpiresOn: json['licence_expires_on'] as String?,
      registrationExpiresOn: json['registration_expires_on'] as String?,
      insuranceExpiresOn: json['insurance_expires_on'] as String?,
    );
  }
}

class RidePassenger {
  const RidePassenger({
    required this.id,
    required this.fullName,
    this.avatarUrl,
  });

  final int id;
  final String fullName;
  final String? avatarUrl;

  factory RidePassenger.fromJson(Map<String, dynamic> json) {
    return RidePassenger(
      id: (json['id'] as num?)?.toInt() ?? 0,
      fullName:
          (json['full_name'] as String?) ?? (json['name'] as String?) ?? '',
      avatarUrl: json['avatar_url'] as String?,
    );
  }
}

class RideData {
  final Ride ride;
  final Driver driver;
  final List<RidePassenger> joinedUsers;
  final int availableSeats;
  final bool hasPassengers;
  final double? headingDeg;
  final int? distanceM;
  final String? myRole;

  RideData({
    required this.ride,
    required this.driver,
    this.joinedUsers = const [],
    required this.availableSeats,
    this.hasPassengers = false,
    this.headingDeg,
    this.distanceM,
    this.myRole,
  });

  factory RideData.fromJson(Map<String, dynamic> json) {
    final rawJoined = json['joined_users'] as List<dynamic>? ?? const [];
    return RideData(
      ride: Ride.fromJson(json['ride']),
      driver: Driver.fromJson(json['driver']),
      joinedUsers: rawJoined
          .whereType<Map<String, dynamic>>()
          .map(RidePassenger.fromJson)
          .toList(growable: false),
      availableSeats: json['available_seats'],
      hasPassengers: json['has_passengers'] ?? false,
      headingDeg: (json['heading_deg'] as num?)?.toDouble(),
      distanceM: (json['distance_m'] as num?)?.toInt(),
      myRole: json['my_role'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RideData && other.ride.id == ride.id;
  }

  @override
  int get hashCode => ride.id.hashCode;
}

class Ride {
  final int id;
  final int userId;
  final String carNumber;
  final String carModel;
  final int passengerCount;
  final double price;
  final String fromLocation;
  final String toLocation;
  final double fromLatitude;
  final double fromLongitude;
  final double toLatitude;
  final double toLongitude;
  final DateTime departureTime;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  Ride({
    required this.id,
    required this.userId,
    required this.carNumber,
    required this.carModel,
    required this.passengerCount,
    required this.price,
    required this.fromLocation,
    required this.toLocation,
    required this.fromLatitude,
    required this.fromLongitude,
    required this.toLatitude,
    required this.toLongitude,
    required this.departureTime,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Ride.fromJson(Map<String, dynamic> json) {
    return Ride(
      id: json['id'],
      userId: json['user_id'],
      carNumber: json['car_number'],
      carModel: json['car_model'],
      passengerCount: json['passenger_count'],
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      fromLocation: json['from_location'],
      toLocation: json['to_location'],
      fromLatitude: (json['from_latitude'] as num).toDouble(),
      fromLongitude: (json['from_longitude'] as num).toDouble(),
      toLatitude: (json['to_latitude'] as num).toDouble(),
      toLongitude: (json['to_longitude'] as num).toDouble(),
      departureTime: DateTime.parse(json['departure_time']).toLocal(),
      status: json['status'],
      createdAt: DateTime.parse(json['created_at']).toLocal(),
      updatedAt: DateTime.parse(json['updated_at']).toLocal(),
    );
  }
}

class Driver {
  final int id;
  final String fullName;
  final String email;
  final String phone;
  final bool phoneVerified;
  final double latitude;
  final double longitude;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? avatarUrl;

  Driver({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.phoneVerified,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
    required this.updatedAt,
    this.avatarUrl,
  });

  factory Driver.fromJson(Map<String, dynamic> json) {
    return Driver(
      avatarUrl: json['avatar_url'] as String?,
      id: json['id'],
      fullName: json['full_name'],
      email: json['email'],
      phone: json['phone'],
      phoneVerified: json['phone_verified'],
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: DateTime.parse(json['updated_at']),
    );
  }
}
