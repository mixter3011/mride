import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/home_car_markers.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import 'package:mride/features/notifications/domain/entities/notification_entity.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/shared/themes/shad_theme.dart';

RideData _ride({
  required int id,
  required int userId,
  double? headingDeg,
  String? myRole,
  DateTime? departure,
}) {
  final time = departure ?? DateTime(2026, 12, 11, 8, 25);
  return RideData(
    ride: Ride(
      id: id,
      userId: userId,
      carNumber: 'HR51AB1234',
      carModel: 'Honda City',
      passengerCount: 3,
      price: 45,
      fromLocation: 'Sector 31',
      toLocation: 'MRIIRS Gate 1',
      fromLatitude: 28.45 + id * 0.001,
      fromLongitude: 77.28 + id * 0.001,
      toLatitude: 28.46,
      toLongitude: 77.29,
      departureTime: time,
      status: 'active',
      createdAt: time,
      updatedAt: time,
    ),
    driver: Driver(
      id: userId,
      fullName: 'Dr. Faculty $userId',
      email: 'f$userId@mriu.edu.in',
      phone: '+911234567890',
      phoneVerified: true,
      latitude: 28.45,
      longitude: 77.28,
      createdAt: time,
      updatedAt: time,
    ),
    availableSeats: 2,
    headingDeg: headingDeg,
    myRole: myRole,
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
  Future<int> getUnreadCount() async => 2;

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
  _FakeRideService({this.mine = const [], this.nearby = const []});

  final List<RideData> mine;
  final List<RideData> nearby;

  @override
  Future<List<RideData>> getMyRides() async => mine;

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
  group('HomeCarMarkers', () {
    test('normalizes heading_deg safely into [0, 360)', () {
      expect(normalizeHeadingDeg(null), 0.0);
      expect(normalizeHeadingDeg(double.nan), 0.0);
      expect(normalizeHeadingDeg(135.5), 135.5);
      expect(normalizeHeadingDeg(-90), 270.0);
      expect(normalizeHeadingDeg(450), 90.0);
    });

    test('caps animated car markers and pulse circles at 20', () {
      final items = List.generate(
        28,
        (i) => HomeRideItem(
          data: _ride(id: i + 1, userId: i + 100, headingDeg: i * 15.0),
          role: i == 0 ? HomeRideRole.driver : null,
        ),
      );

      final specs = buildCarMarkerSpecs(items: items, selectedRideId: 2);
      expect(specs.length, 28);
      expect(specs.where((s) => s.isAnimated).length, maxAnimatedCarMarkers);
      expect(specs.first.isOwn, isTrue);
      expect(specs[1].isSelected, isTrue);
      expect(specs[1].headingDeg, 15.0);
      expect(specs[1].timeChipLabel, '8:25 AM');

      final lightPalette = StitchPalette(Brightness.light);
      final circles = buildIdlePulseCircles(
        specs: specs,
        palette: lightPalette,
        pulseStep: 1,
      );
      expect(circles.length, maxAnimatedCarMarkers);

      final reducedSpecs = buildCarMarkerSpecs(
        items: items,
        selectedRideId: 2,
        animationsDisabled: true,
      );
      expect(reducedSpecs.where((s) => s.isAnimated), isEmpty);
      expect(
        buildIdlePulseCircles(
          specs: reducedSpecs,
          palette: lightPalette,
          pulseStep: 1,
        ),
        isEmpty,
      );
    });
  });

  group('HomeCubit marker and card sync', () {
    test('pins own rides first and updates selectedRideId cleanly', () async {
      final service = _FakeRideService(
        mine: [_ride(id: 10, userId: 7, headingDeg: 45, myRole: 'driver')],
        nearby: [
          _ride(id: 10, userId: 7, headingDeg: 45, myRole: 'driver'),
          _ride(id: 20, userId: 9, headingDeg: 210),
        ],
      );
      final cubit = HomeCubit(_FakeUserRepo(), service, _FakeNotifRepo());
      addTearDown(cubit.close);

      await cubit.loadUserProfile();
      final loaded = cubit.state as HomeLoaded;
      final ordered = cubit.orderedItemsFor(loaded);

      expect(ordered.map((i) => i.id), [10, 20]);
      expect(ordered.first.role, HomeRideRole.driver);

      cubit.selectRide(20, panCamera: false);
      expect((cubit.state as HomeLoaded).selectedRideId, 20);
      expect(cubit.findRideById(20)?.headingDeg, 210);
    });
  });
}
