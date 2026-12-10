import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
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
    required double toLat,
    required double toLng,
    required double radius,
    String? currentUserId,
  }) async => NearbyRidesResponse(message: 'ok', data: nearby);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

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
