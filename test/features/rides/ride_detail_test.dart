import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/rides/presentation/bloc/ride_detail_cubit.dart';
import 'package:mride/features/rides/presentation/ride_detail_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _FakeUserRepository implements UserRepository {
  _FakeUserRepository(this.profile);

  final UserEntity profile;

  @override
  Future<UserEntity> getUserProfile() async => profile;

  @override
  Future<void> logout() async {}
}

class _FakeRideService extends RideService {
  _FakeRideService({this.rideById, this.verification});

  RideData? rideById;
  DriverVerificationSummary? verification;

  int joinCalls = 0;
  String? lastJoinIdempotencyKey;
  int leaveCalls = 0;
  String? lastLeaveIdempotencyKey;
  int startCalls = 0;
  int completeCalls = 0;
  int deleteCalls = 0;
  int verificationCalls = 0;

  @override
  Future<RideData?> findRideById(int rideId) async => rideById;

  @override
  Future<List<RideData>> getMyRides() async => const [];

  @override
  Future<DriverVerificationSummary?> getDriverVerification(int rideId) async {
    verificationCalls++;
    return verification;
  }

  @override
  Future<bool> joinRide(int rideId, {String? idempotencyKey}) async {
    joinCalls++;
    lastJoinIdempotencyKey = idempotencyKey;
    return true;
  }

  @override
  Future<bool> leaveRide(int rideId, {String? idempotencyKey}) async {
    leaveCalls++;
    lastLeaveIdempotencyKey = idempotencyKey;
    return true;
  }

  @override
  Future<bool> startRide(int rideId) async {
    startCalls++;
    return true;
  }

  @override
  Future<bool> completeRide(int rideId) async {
    completeCalls++;
    return true;
  }

  @override
  Future<bool> deleteRide(int rideId) async {
    deleteCalls++;
    return true;
  }
}

RideData _makeRide({
  int id = 101,
  int driverId = 10,
  String driverName = 'Dr. Ananya Sharma',
  String status = 'active',
  int passengerCount = 3,
  int availableSeats = 1,
  double price = 45,
  String carModel = 'Honda City',
  String carNumber = 'HR51AB4821',
  List<RidePassenger> joinedUsers = const [],
  String? myRole,
}) {
  final now = DateTime.now().add(const Duration(hours: 3));
  return RideData(
    ride: Ride(
      id: id,
      userId: driverId,
      carNumber: carNumber,
      carModel: carModel,
      passengerCount: passengerCount,
      price: price,
      fromLocation: 'Sector 31',
      toLocation: 'MRIIRS Gate 1',
      fromLatitude: 28.441,
      fromLongitude: 77.314,
      toLatitude: 28.450,
      toLongitude: 77.283,
      departureTime: now,
      status: status,
      createdAt: now.subtract(const Duration(hours: 1)),
      updatedAt: now.subtract(const Duration(hours: 1)),
    ),
    driver: Driver(
      id: driverId,
      fullName: driverName,
      email: 'ananya@mriu.edu.in',
      phone: '9876543210',
      phoneVerified: true,
      latitude: 28.441,
      longitude: 77.314,
      createdAt: now.subtract(const Duration(days: 30)),
      updatedAt: now.subtract(const Duration(days: 1)),
      avatarUrl: null,
    ),
    joinedUsers: joinedUsers,
    availableSeats: availableSeats,
    hasPassengers: joinedUsers.isNotEmpty,
    distanceM: 9400,
    myRole: myRole,
  );
}

UserEntity _makeUser({String id = '22', String name = 'Prof. Vikram Rao'}) {
  return UserEntity(id: id, name: name, email: 'vikram@mriu.edu.in');
}

Widget _wrapScreen({
  required RideDetailCubit cubit,
  int rideId = 101,
  ThemeMode themeMode = ThemeMode.light,
  RideDetailMapBuilder? mapBuilder,
}) {
  return ShadApp(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    home: BlocProvider<RideDetailCubit>.value(
      value: cubit,
      child: RideDetailScreen(
        rideId: rideId,
        mapBuilder:
            mapBuilder ??
            (context, state) => SizedBox(
              key: ValueKey(
                'map_points_${state.routePoints.length}_fallback_${state.routeIsFallback}',
              ),
            ),
      ),
    ),
  );
}

void main() {
  group('RideDetailScreen and RideDetailCubit (F09)', () {
    testWidgets(
      'notJoined variant confirms join with Idempotency-Key and loads verification',
      (tester) async {
        final ride = _makeRide(
          joinedUsers: [RidePassenger(id: 30, fullName: 'Dr. Rajeshwar Verma')],
        );
        final service = _FakeRideService(
          rideById: ride,
          verification: const DriverVerificationSummary(
            verified: true,
            vehicleModel: 'Honda City',
            maskedPlate: '****4821',
          ),
        );
        var routeFetchCalls = 0;
        final routeCache = RoutePolylineCache(
          fetcher: (origin, dest) async {
            routeFetchCalls++;
            return [origin, const LatLng(28.445, 77.300), dest];
          },
        );
        final cubit = RideDetailCubit(
          rideId: 101,
          rideService: service,
          userRepository: _FakeUserRepository(_makeUser(id: '22')),
          routeCache: routeCache,
          initialRide: ride,
        );
        addTearDown(cubit.close);
        await cubit.load();

        await tester.pumpWidget(_wrapScreen(cubit: cubit));
        await tester.pumpAndSettle();

        expect(find.text('Sector 31 → MRIIRS Gate 1'), findsOneWidget);
        expect(find.text('₹45'), findsOneWidget);
        expect(find.text('per seat'), findsOneWidget);
        expect(find.text('Honda City'), findsOneWidget);
        expect(find.text('Upcoming'), findsOneWidget);
        expect(find.text('Dr. Ananya Sharma'), findsOneWidget);
        expect(find.text('Dr. Rajeshwar Verma'), findsOneWidget);
        expect(find.text('1 seat available'), findsOneWidget);
        expect(find.text('Join ride'), findsOneWidget);
        // Must not expose raw plate or Verified driver before joining.
        expect(find.text('HR51AB4821'), findsNothing);
        expect(find.text('Verified driver'), findsNothing);
        expect(find.text('RC verified'), findsNothing);
        expect(routeFetchCalls, 1);
        expect(
          find.byKey(const ValueKey('map_points_3_fallback_false')),
          findsOneWidget,
        );

        await tester.tap(find.text('Join ride'));
        await tester.pumpAndSettle();
        expect(find.text('Join this ride?'), findsOneWidget);

        // Confirm join in dialog.
        await tester.tap(find.text('Join ride').last);
        await tester.pumpAndSettle();

        expect(service.joinCalls, 1);
        expect(service.lastJoinIdempotencyKey, isNotNull);
        expect(service.lastJoinIdempotencyKey!.isNotEmpty, isTrue);
        expect(service.verificationCalls, 1);

        // Now in joined variant with API masked_plate verbatim and Verified driver chip.
        expect(find.text('****4821'), findsOneWidget);
        expect(find.text('Verified driver'), findsOneWidget);
        expect(find.text('RC verified'), findsNothing);
        expect(find.text('Leave ride'), findsOneWidget);
        expect(find.text('Open ride chat'), findsOneWidget);
      },
    );

    testWidgets(
      'joined variant hides Verified driver when verified is false and never fakes masked plate',
      (tester) async {
        final ride = _makeRide(
          myRole: 'passenger',
          joinedUsers: [RidePassenger(id: 22, fullName: 'Prof. Vikram Rao')],
        );
        final service = _FakeRideService(
          rideById: ride,
          verification: const DriverVerificationSummary(
            verified: false,
            vehicleModel: 'Honda City',
            maskedPlate: null,
          ),
        );
        final cubit = RideDetailCubit(
          rideId: 101,
          rideService: service,
          userRepository: _FakeUserRepository(_makeUser(id: '22')),
          initialRide: ride,
        );
        addTearDown(cubit.close);
        await cubit.load();

        await tester.pumpWidget(
          _wrapScreen(cubit: cubit, themeMode: ThemeMode.dark),
        );
        await tester.pumpAndSettle();

        expect(find.text('Verified driver'), findsNothing);
        expect(find.text('HR51AB4821'), findsNothing);
        expect(find.text('Leave ride'), findsOneWidget);

        // Leave flow with Stitch confirm dialog.
        await tester.tap(find.text('Leave ride'));
        await tester.pumpAndSettle();
        expect(find.text('Leave this ride?'), findsOneWidget);
        expect(find.text('Keep seat'), findsOneWidget);

        await tester.tap(find.text('Leave ride').last);
        await tester.pumpAndSettle();

        expect(service.leaveCalls, 1);
        expect(service.lastLeaveIdempotencyKey, isNotNull);
        expect(find.text('Join ride'), findsOneWidget);
      },
    );

    testWidgets(
      'driver variant supports Start -> Complete lifecycle and Cancel confirm dialog',
      (tester) async {
        final ride = _makeRide(driverId: 22, myRole: 'driver');
        final service = _FakeRideService(rideById: ride);
        final cubit = RideDetailCubit(
          rideId: 101,
          rideService: service,
          userRepository: _FakeUserRepository(_makeUser(id: '22')),
          initialRide: ride,
        );
        addTearDown(cubit.close);
        await cubit.load();

        await tester.pumpWidget(_wrapScreen(cubit: cubit));
        await tester.pumpAndSettle();

        expect(find.text('HR51AB4821'), findsOneWidget);
        expect(find.text('Start ride'), findsOneWidget);
        expect(find.text('Cancel ride'), findsOneWidget);
        expect(find.text('Open ride chat'), findsOneWidget);

        // Start ride.
        service.rideById = _makeRide(
          driverId: 22,
          myRole: 'driver',
          status: 'started',
        );
        await tester.tap(find.text('Start ride'));
        await tester.pumpAndSettle();
        expect(service.startCalls, 1);
        expect(find.text('In progress'), findsOneWidget);
        expect(find.text('Complete ride'), findsOneWidget);

        // Complete ride.
        await tester.tap(find.text('Complete ride'));
        await tester.pumpAndSettle();
        expect(service.completeCalls, 1);
        expect(find.text('Completed'), findsOneWidget);
        expect(
          find.text('This ride has been completed. Seat bookings are closed.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('driver cancel dialog calls deleteRide and marks cancelled', (
      tester,
    ) async {
      final ride = _makeRide(driverId: 22, myRole: 'driver');
      final service = _FakeRideService(rideById: ride);
      final cubit = RideDetailCubit(
        rideId: 101,
        rideService: service,
        userRepository: _FakeUserRepository(_makeUser(id: '22')),
        initialRide: ride,
      );
      addTearDown(cubit.close);
      await cubit.load();

      await tester.pumpWidget(_wrapScreen(cubit: cubit));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel ride'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel this ride?'), findsOneWidget);

      await tester.tap(find.text('Cancel ride').last);
      await tester.pumpAndSettle();

      expect(service.deleteCalls, 1);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(
        find.text('This ride was cancelled. Seat bookings are closed.'),
        findsOneWidget,
      );
    });

    testWidgets('full and expired variants disable booking actions', (
      tester,
    ) async {
      final fullRide = _makeRide(availableSeats: 0);
      final fullCubit = RideDetailCubit(
        rideId: 101,
        rideService: _FakeRideService(rideById: fullRide),
        userRepository: _FakeUserRepository(_makeUser(id: '22')),
        initialRide: fullRide,
      );
      addTearDown(fullCubit.close);
      await fullCubit.load();

      await tester.pumpWidget(_wrapScreen(cubit: fullCubit));
      await tester.pumpAndSettle();

      final fullButton = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(fullButton.onPressed, isNull);
      expect(find.text('Ride full'), findsWidgets);

      final expiredRide = _makeRide(status: 'expired');
      final expiredCubit = RideDetailCubit(
        rideId: 101,
        rideService: _FakeRideService(rideById: expiredRide),
        userRepository: _FakeUserRepository(_makeUser(id: '22')),
        initialRide: expiredRide,
      );
      addTearDown(expiredCubit.close);
      await expiredCubit.load();

      await tester.pumpWidget(_wrapScreen(cubit: expiredCubit));
      await tester.pumpAndSettle();

      expect(find.text('Expired'), findsOneWidget);
      expect(
        find.text('This ride has expired. Seat bookings are closed.'),
        findsOneWidget,
      );
    });

    testWidgets('shows Ride not found state when ride is inaccessible', (
      tester,
    ) async {
      final cubit = RideDetailCubit(
        rideId: 404,
        rideService: _FakeRideService(rideById: null),
        userRepository: _FakeUserRepository(_makeUser(id: '22')),
      );
      addTearDown(cubit.close);
      await cubit.load();

      await tester.pumpWidget(_wrapScreen(cubit: cubit, rideId: 404));
      await tester.pumpAndSettle();

      expect(find.text('Ride not found'), findsOneWidget);
      expect(find.text('Go to My Rides'), findsOneWidget);
    });
  });
}
