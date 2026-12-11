import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/history/presentation/bloc/history_cubit.dart';
import 'package:mride/features/history/presentation/history_screen.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _FakeUserRepository implements UserRepository {
  _FakeUserRepository({this.userId = '7'});

  final String userId;

  @override
  Future<UserEntity> getUserProfile() async => UserEntity(
    id: userId,
    name: 'Dr. Meera Nair',
    email: 'meera.nair@mriu.edu.in',
    latitude: 28.45,
    longitude: 77.28,
  );

  @override
  Future<void> logout() async {}
}

class _FakeRideService extends RideService {
  _FakeRideService({
    this.myRides = const [],
    this.historyPages = const {},
    this.failMyRides = false,
  });

  final List<RideData> myRides;
  final Map<String, RideHistoryPage> historyPages;
  final bool failMyRides;
  final List<String> historyCalls = [];

  @override
  Future<List<RideData>> getMyRides() async {
    if (failMyRides) throw Exception('network error');
    return myRides;
  }

  @override
  Future<RideHistoryPage> getRideHistory({
    required String role,
    String? status,
    String? cursor,
    int limit = 20,
  }) async {
    final key = '$role|${status ?? ''}|${cursor ?? ''}';
    historyCalls.add(key);
    return historyPages[key] ??
        const RideHistoryPage(rides: [], nextCursor: '');
  }

  @override
  Future<bool> leaveRide(int rideId, {String? idempotencyKey}) async => true;
}

RideData _sampleRide({
  required int id,
  required int userId,
  required String from,
  required String to,
  String status = 'active',
  double price = 45,
}) {
  final now = DateTime.now().add(const Duration(hours: 2));
  return RideData(
    ride: Ride(
      id: id,
      userId: userId,
      carNumber: 'HR51AB1234',
      carModel: 'Honda City',
      passengerCount: 3,
      price: price,
      fromLocation: from,
      toLocation: to,
      fromLatitude: 28.45,
      fromLongitude: 77.28,
      toLatitude: 28.46,
      toLongitude: 77.29,
      departureTime: now,
      status: status,
      createdAt: now,
      updatedAt: now,
    ),
    driver: Driver(
      id: userId,
      fullName: userId == 7 ? 'Dr. Meera Nair' : 'Dr. Arjun Rao',
      email: 'faculty@mriu.edu.in',
      phone: '+919876543210',
      phoneVerified: true,
      latitude: 28.45,
      longitude: 77.28,
      createdAt: now,
      updatedAt: now,
    ),
    availableSeats: 1,
    hasPassengers: true,
  );
}

Widget _wrapHistoryScreen(
  HistoryCubit cubit, {
  ThemeMode themeMode = ThemeMode.light,
  Key? screenKey,
}) {
  return ShadApp(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    home: BlocProvider<HistoryCubit>.value(
      value: cubit,
      child: HistoryScreen(key: screenKey),
    ),
  );
}

void main() {
  group('HistoryCubit', () {
    test('splits created and joined rides and paginates history', () async {
      final service = _FakeRideService(
        myRides: [
          _sampleRide(
            id: 1,
            userId: 7,
            from: 'Sector 31',
            to: 'MRIIRS Gate 1',
            status: 'started',
          ),
          _sampleRide(id: 2, userId: 9, from: 'MRIIRS Gate 1', to: 'Sector 21'),
        ],
        historyPages: {
          'created||': RideHistoryPage(
            rides: [
              RideHistoryItem(
                id: 101,
                fromLocation: 'Sector 31',
                toLocation: 'MRIIRS Gate 1',
                departureTime: DateTime.now().subtract(const Duration(days: 2)),
                status: 'completed',
              ),
            ],
            nextCursor: 'cursor-page-2',
          ),
          'created||cursor-page-2': RideHistoryPage(
            rides: [
              RideHistoryItem(
                id: 100,
                fromLocation: 'MRIIRS Gate 1',
                toLocation: 'Sector 31',
                departureTime: DateTime.now().subtract(const Duration(days: 4)),
                status: 'expired',
              ),
            ],
            nextCursor: '',
          ),
          'joined|completed|': RideHistoryPage(
            rides: [
              RideHistoryItem(
                id: 99,
                fromLocation: 'Nehru Ground',
                toLocation: 'MRIIRS Gate 1',
                departureTime: DateTime.now().subtract(const Duration(days: 5)),
                status: 'completed',
              ),
            ],
            nextCursor: '',
          ),
        },
      );
      final cubit = HistoryCubit(
        service,
        userRepository: _FakeUserRepository(userId: '7'),
      );
      addTearDown(cubit.close);

      await cubit.loadMyRides();
      final loaded = cubit.state as HistoryLoaded;
      expect(loaded.createdRides.map((r) => r.ride.id), [1]);
      expect(loaded.joinedRides.map((r) => r.ride.id), [2]);

      await cubit.selectTab(MyRidesTab.history);
      final page1 = cubit.state as HistoryLoaded;
      expect(page1.historyRides.map((r) => r.id), [101]);
      expect(page1.hasMoreHistory, isTrue);

      await cubit.loadMoreHistory();
      final page2 = cubit.state as HistoryLoaded;
      expect(page2.historyRides.map((r) => r.id), [101, 100]);
      expect(page2.hasMoreHistory, isFalse);

      await cubit.setHistoryRole(RideHistoryRole.joined);
      await cubit.setHistoryStatus(RideHistoryStatusFilter.completed);
      final filtered = cubit.state as HistoryLoaded;
      expect(filtered.historyRides.map((r) => r.id), [99]);
    });
  });

  group('HistoryScreen widget tests', () {
    testWidgets('renders Created, Joined, and History tabs with pagination', (
      tester,
    ) async {
      final service = _FakeRideService(
        myRides: [
          _sampleRide(
            id: 1,
            userId: 7,
            from: 'Sector 31',
            to: 'MRIIRS Gate 1',
            status: 'started',
          ),
          _sampleRide(id: 2, userId: 9, from: 'MRIIRS Gate 1', to: 'Sector 21'),
        ],
        historyPages: {
          'created||': RideHistoryPage(
            rides: [
              RideHistoryItem(
                id: 50,
                fromLocation: 'Sector 31',
                toLocation: 'MRIIRS Gate 1',
                departureTime: DateTime.now().subtract(const Duration(days: 2)),
                status: 'completed',
              ),
            ],
            nextCursor: 'next-1',
          ),
          'created||next-1': RideHistoryPage(
            rides: [
              RideHistoryItem(
                id: 49,
                fromLocation: 'MRIIRS Gate 1',
                toLocation: 'Nehru Ground',
                departureTime: DateTime.now().subtract(const Duration(days: 3)),
                status: 'cancelled',
              ),
            ],
            nextCursor: '',
          ),
        },
      );
      final cubit = HistoryCubit(
        service,
        userRepository: _FakeUserRepository(userId: '7'),
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(_wrapHistoryScreen(cubit));
      await tester.pumpAndSettle();

      expect(find.text('My Rides'), findsOneWidget);
      expect(find.text('In progress'), findsOneWidget);
      expect(find.text('Live now'), findsNothing);
      expect(find.text('Open live trip'), findsNothing);
      expect(find.text('₹45 / seat'), findsOneWidget);
      expect(find.text('View ride'), findsOneWidget);

      await tester.tap(find.text('Joined'));
      await tester.pumpAndSettle();
      expect(find.text('MRIIRS Gate 1 → Sector 21'), findsOneWidget);
      expect(find.text('Dr. Arjun Rao'), findsOneWidget);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Completed'), findsWidgets);
      expect(find.text('Load more'), findsOneWidget);

      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('MRIIRS Gate 1 → Nehru Ground'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
    });

    testWidgets('renders empty and error states in dark mode', (tester) async {
      final emptyCubit = HistoryCubit(
        _FakeRideService(),
        userRepository: _FakeUserRepository(),
      );
      addTearDown(emptyCubit.close);

      await tester.pumpWidget(
        _wrapHistoryScreen(emptyCubit, themeMode: ThemeMode.dark),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text('Offer a ride'), findsOneWidget);

      final errorCubit = HistoryCubit(
        _FakeRideService(failMyRides: true),
        userRepository: _FakeUserRepository(),
      );
      addTearDown(errorCubit.close);

      await tester.pumpWidget(
        _wrapHistoryScreen(
          errorCubit,
          themeMode: ThemeMode.dark,
          screenKey: const ValueKey('error-screen'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });
}
