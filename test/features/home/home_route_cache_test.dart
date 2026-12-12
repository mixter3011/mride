import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

RideData _rideWithRoute({
  required int id,
  required LatLng origin,
  required LatLng destination,
}) {
  final now = DateTime(2026, 12, 11, 8, 25);
  return RideData(
    ride: Ride(
      id: id,
      userId: 9,
      carNumber: 'HR51AB1234',
      carModel: 'Honda City',
      passengerCount: 3,
      price: 45,
      fromLocation: 'Sector 31',
      toLocation: 'MRIIRS Gate 1',
      fromLatitude: origin.latitude,
      fromLongitude: origin.longitude,
      toLatitude: destination.latitude,
      toLongitude: destination.longitude,
      departureTime: now,
      status: 'active',
      createdAt: now,
      updatedAt: now,
    ),
    driver: Driver(
      id: 9,
      fullName: 'Dr. Ananya Sharma',
      email: 'ananya@mriu.edu.in',
      phone: '+911234567890',
      phoneVerified: true,
      latitude: origin.latitude,
      longitude: origin.longitude,
      createdAt: now,
      updatedAt: now,
    ),
    availableSeats: 2,
  );
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<UserEntity> getUserProfile() async => const UserEntity(
    id: '7',
    name: 'Dr. Meera Nair',
    email: 'meera@mriu.edu.in',
    latitude: 28.45,
    longitude: 77.28,
  );

  @override
  Future<void> logout() async {}
}

class _FakeNotifRepo implements NotificationRepository {
  @override
  Future<int> getUnreadCount() async => 0;

  @override
  Future<List<NotificationEntity>> getNotifications() async => const [];

  @override
  Future<void> markAsRead(String notificationId) async {}

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> cacheNotifications(
    List<NotificationEntity> notifications,
  ) async {}

  @override
  Future<List<NotificationEntity>> getCachedNotifications() async => const [];
}

class _FakeRideService extends RideService {
  _FakeRideService(this.nearby);
  final List<RideData> nearby;

  @override
  Future<List<RideData>> getMyRides() async => const [];

  @override
  Future<NearbyRidesResponse> getNearbyRides({
    required double fromLat,
    required double fromLng,
    double? toLat,
    double? toLng,
    required double radius,
    int windowHours = 24,
  }) async => NearbyRidesResponse(message: 'ok', data: nearby);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test(
    'Home refresh shows other drivers’ same-day and future offers',
    () async {
      final offers = <Map<String, dynamic>>[];
      var nearbyUnavailable = false;
      final transport = Dio(BaseOptions(baseUrl: DioClient.baseUrl));
      final client = DioClient.test();
      await client.init(transport: transport);
      addTearDown(client.dispose);
      transport.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            final departureStamp = request.data is Map
                ? request.data['departure_time'] as String?
                : null;
            switch (request.path) {
              case '/ride/create':
                expect(request.headers['Authorization'], 'Bearer test-driver');
                expect(request.method, 'POST');
                final body = request.data as Map<String, dynamic>;
                expect(departureStamp, endsWith('Z'));
                offers.add({
                  'ride': {
                    ...body,
                    'id': offers.length + 1,
                    'user_id': 9,
                    'from_latitude': 28.45,
                    'from_longitude': 77.28,
                    'to_latitude': 28.46,
                    'to_longitude': 77.29,
                    'status': 'active',
                    'created_at': '2026-12-12T03:00:00Z',
                    'updated_at': '2026-12-12T03:00:00Z',
                  },
                  'driver': {
                    'id': 9,
                    'full_name': 'Test Driver',
                    'email': 'driver@example.test',
                    'phone_verified': false,
                    'phone': null,
                    'latitude': null,
                    'longitude': null,
                    'created_at': '2026-12-12T03:00:00Z',
                    'updated_at': '2026-12-12T03:00:00Z',
                    'avatar_url': null,
                  },
                  'available_seats': 3,
                  'has_passengers': false,
                  'is_live': false,
                });
              case '/rides/my':
                expect(
                  request.headers['Authorization'],
                  'Bearer test-passenger',
                );
              case '/rides/nearby':
                expect(
                  request.headers['Authorization'],
                  'Bearer test-passenger',
                );
                expect(request.method, 'GET');
                expect(request.data, isNull);
                expect(request.queryParameters, {
                  'from_lat': 28.45,
                  'from_lng': 77.28,
                  'radius': 10,
                  'window_hours': 168,
                });
                if (nearbyUnavailable) {
                  handler.reject(DioException(requestOptions: request));
                  return;
                }
              case '/rides/search':
                handler.resolve(
                  Response<Map<String, dynamic>>(
                    requestOptions: request,
                    statusCode: 200,
                    data: {'message': 'OK', 'data': null},
                  ),
                );
                return;
              default:
                fail('Unexpected API path ${request.path}');
            }
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: request,
                statusCode: 200,
                data: {
                  'message': 'OK',
                  'data': request.path == '/rides/nearby' ? offers : [],
                },
              ),
            );
          },
        ),
      );
      final rides = RideService(dioClient: client);
      final home = HomeCubit(_FakeUserRepo(), rides, _FakeNotifRepo());
      addTearDown(home.close);
      await client.saveTokens('test-passenger', 'test-refresh');
      await home.loadUserProfile();
      expect(home.orderedItemsFor(home.state as HomeLoaded), isEmpty);

      await client.saveTokens('test-driver', 'test-refresh');
      final departures = [
        DateTime(2026, 12, 12, 18),
        DateTime(2026, 12, 15, 8),
      ];
      for (final departure in departures) {
        expect(
          await rides.createRide(
            carNumber: 'HR51AB1234',
            carModel: 'Test car',
            passengerCount: 3,
            price: 45,
            fromLocation: 'Sector 31',
            toLocation: 'Campus Gate 1',
            departureTime: departure,
          ),
          isTrue,
        );
      }
      await client.saveTokens('test-passenger', 'test-refresh');
      await home.refreshRides();

      final state = home.state as HomeLoaded;
      final visible = home.orderedItemsFor(state);
      expect(state.ridesRefreshFailed, isFalse);
      expect(visible.map((item) => item.id), [1, 2]);
      expect(visible.map((item) => item.role), [null, null]);
      expect(visible.map((item) => item.data.ride.departureTime), departures);

      nearbyUnavailable = true;
      await home.refreshRides();
      final failedState = home.state as HomeLoaded;
      expect(failedState.ridesRefreshFailed, isTrue);
      expect(failedState.isRefreshingRides, isFalse);
      expect(home.orderedItemsFor(failedState).map((item) => item.id), [1, 2]);
      expect(
        await rides.searchRidesByText(from: 'Unknown pickup', to: 'Campus'),
        isEmpty,
      );
    },
  );

  group('RoutePolylineCache', () {
    test(
      'requests each origin/destination pair once and deduplicates in-flight',
      () async {
        var calls = 0;
        final completer = Completer<List<LatLng>?>();
        final cache = RoutePolylineCache(
          fetcher: (origin, destination) {
            calls++;
            return completer.future;
          },
        );

        const a = LatLng(28.45001, 77.28001);
        const b = LatLng(28.46001, 77.29001);
        final f1 = cache.getRoute(a, b);
        final f2 = cache.getRoute(a, b);
        expect(calls, 1);

        completer.complete(const [a, LatLng(28.455, 77.285), b]);
        final r1 = await f1;
        final r2 = await f2;
        expect(r1.isFallback, isFalse);
        expect(r1.points.length, 3);
        expect(r2.points.length, 3);

        final r3 = await cache.getRoute(a, b);
        expect(r3.points.length, 3);
        expect(calls, 1);
      },
    );

    test(
      'falls back to a straight line when the route request fails',
      () async {
        final cache = RoutePolylineCache(
          fetcher: (_, _) async => throw Exception('offline'),
        );

        const a = LatLng(28.45, 77.28);
        const b = LatLng(28.46, 77.29);
        final result = await cache.getRoute(a, b);

        expect(result.isFallback, isTrue);
        expect(result.points, const [a, b]);
      },
    );
  });

  group('HomeCubit route selection', () {
    test(
      'caches route across rides with the same pair and never fetches on pan',
      () async {
        const origin = LatLng(28.45, 77.28);
        const dest = LatLng(28.46, 77.29);
        var fetchCalls = 0;

        final routeCache = RoutePolylineCache(
          fetcher: (o, d) async {
            fetchCalls++;
            return [o, const LatLng(28.455, 77.285), d];
          },
        );

        final cubit = HomeCubit(
          _FakeUserRepo(),
          _FakeRideService([
            _rideWithRoute(id: 1, origin: origin, destination: dest),
            _rideWithRoute(id: 2, origin: origin, destination: dest),
          ]),
          _FakeNotifRepo(),
          routeCache: routeCache,
        );
        addTearDown(cubit.close);

        await cubit.loadUserProfile();
        expect(fetchCalls, 0);

        await cubit.onCameraMove(
          const CameraPosition(target: LatLng(28.451, 77.281), zoom: 14),
        );
        expect(fetchCalls, 0);

        await cubit.selectRide(1, panCamera: false);
        expect(fetchCalls, 1);
        final first = cubit.state as HomeLoaded;
        expect(first.selectedRoutePoints.length, 3);
        expect(first.selectedRouteIsFallback, isFalse);

        await cubit.selectRide(2, panCamera: false);
        expect(fetchCalls, 1);
        final second = cubit.state as HomeLoaded;
        expect(second.selectedRideId, 2);
        expect(second.selectedRoutePoints.length, 3);
      },
    );

    test(
      'uses straight-line fallback when route lookup returns null',
      () async {
        const origin = LatLng(28.45, 77.28);
        const dest = LatLng(28.46, 77.29);

        final cubit = HomeCubit(
          _FakeUserRepo(),
          _FakeRideService([
            _rideWithRoute(id: 3, origin: origin, destination: dest),
          ]),
          _FakeNotifRepo(),
          routeCache: RoutePolylineCache(fetcher: (_, _) async => null),
        );
        addTearDown(cubit.close);

        await cubit.loadUserProfile();
        await cubit.selectRide(3, panCamera: false);

        final loaded = cubit.state as HomeLoaded;
        expect(loaded.selectedRouteIsFallback, isTrue);
        expect(loaded.selectedRoutePoints, const [origin, dest]);
      },
    );
  });
}
