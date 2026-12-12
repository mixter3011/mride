import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/home/presentation/components/nearby_rides_sheet.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

RideData sampleRide({
  required int id,
  required int userId,
  String driverName = 'Dr. Ananya Sharma',
  String? myRole,
  double? headingDeg,
  Duration departsIn = const Duration(hours: 2),
  int seats = 2,
  double price = 45,
  double fromLat = 28.45,
  double fromLng = 77.28,
}) {
  final now = DateTime.now();
  return RideData(
    ride: Ride(
      id: id,
      userId: userId,
      carNumber: 'HR51AB1234',
      carModel: 'Honda City',
      passengerCount: 3,
      price: price,
      fromLocation: 'Sector 31',
      toLocation: 'MRIIRS Gate 1',
      fromLatitude: fromLat,
      fromLongitude: fromLng,
      toLatitude: 28.46,
      toLongitude: 77.29,
      departureTime: now.add(departsIn),
      status: 'active',
      createdAt: now,
      updatedAt: now,
    ),
    driver: Driver(
      id: userId,
      fullName: driverName,
      email: 'd@mriu.edu.in',
      phone: '+911234567890',
      phoneVerified: true,
      latitude: 28.45,
      longitude: 77.28,
      createdAt: now,
      updatedAt: now,
    ),
    availableSeats: seats,
    headingDeg: headingDeg,
    myRole: myRole,
  );
}

Widget wrapSheet({
  required List<HomeRideItem> items,
  bool isLoading = false,
  bool isSearchMode = false,
  bool refreshFailed = false,
  int? selectedRideId,
  ThemeMode themeMode = ThemeMode.light,
  ValueChanged<HomeRideItem>? onJoin,
  VoidCallback? onOffer,
  VoidCallback? onRefresh,
}) {
  return ShadApp(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    home: Scaffold(
      body: Stack(
        children: [
          NearbyRidesSheet(
            items: items,
            isLoading: isLoading,
            isSearchMode: isSearchMode,
            refreshFailed: refreshFailed,
            selectedRideId: selectedRideId,
            onSelect: (_) {},
            onJoin: onJoin ?? (_) {},
            onDetails: (_) {},
            onOfferRide: onOffer ?? () {},
            onRetry: onRefresh ?? () {},
            onClearSearch: () {},
          ),
        ],
      ),
    ),
  );
}

void main() {
  group('buildHomeRideItems', () {
    test('pins own rides first with roles and de-duplicates nearby', () {
      final mine = [
        sampleRide(id: 3, userId: 9, departsIn: const Duration(hours: 5)),
        sampleRide(id: 1, userId: 7, departsIn: const Duration(hours: 1)),
      ];
      final nearby = [
        sampleRide(id: 3, userId: 9),
        sampleRide(id: 8, userId: 11, driverName: 'Prof. Priya Nair'),
      ];

      final items = buildHomeRideItems(
        nearby: nearby,
        mine: mine,
        currentUserId: '7',
      );

      expect(items.map((i) => i.id), [1, 3, 8]);
      expect(items[0].role, HomeRideRole.driver);
      expect(items[1].role, HomeRideRole.passenger);
      expect(items[2].role, isNull);
    });

    test('search mode returns only search results', () {
      final items = buildHomeRideItems(
        nearby: [sampleRide(id: 1, userId: 2)],
        mine: const [],
        currentUserId: '7',
        searchResults: [sampleRide(id: 5, userId: 2)],
        isSearchMode: true,
      );
      expect(items.map((i) => i.id), [5]);
    });
  });

  group('formatDeparture', () {
    test('formats today, tomorrow and later dates', () {
      final now = DateTime(2026, 12, 11, 9, 0);
      expect(
        formatDeparture(DateTime(2026, 12, 11, 8, 25), now: now),
        '08:25 AM',
      );
      expect(
        formatDeparture(DateTime(2026, 12, 12, 17, 15), now: now),
        'Tomorrow, 05:15 PM',
      );
      expect(
        formatDeparture(DateTime(2026, 12, 20, 0, 5), now: now),
        'Dec 20, 12:05 AM',
      );
    });
  });

  group('NearbyRidesSheet', () {
    testWidgets('shows cards with price per seat, role chip and join action', (
      tester,
    ) async {
      HomeRideItem? joined;
      await tester.pumpWidget(
        wrapSheet(
          items: [
            HomeRideItem(
              data: sampleRide(id: 1, userId: 7, driverName: 'Meera Nair'),
              role: HomeRideRole.driver,
            ),
            HomeRideItem(data: sampleRide(id: 2, userId: 9)),
          ],
          onJoin: (item) => joined = item,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 faculty rides nearby'), findsOneWidget);
      expect(find.text('Driver'), findsOneWidget);
      expect(find.text('₹45'), findsWidgets);
      expect(find.text('per seat'), findsWidgets);
      expect(find.textContaining('★'), findsNothing);

      await tester.drag(find.byType(ListView), const Offset(0, -320));
      await tester.pumpAndSettle();

      expect(find.text('Join ride'), findsOneWidget);
      await tester.tap(find.text('Join ride'));
      expect(joined?.id, 2);
    });

    testWidgets('offers refresh and Offer a ride when nearby is empty', (
      tester,
    ) async {
      var offered = false;
      var refreshed = false;
      await tester.pumpWidget(
        wrapSheet(
          items: const [],
          themeMode: ThemeMode.dark,
          onOffer: () => offered = true,
          onRefresh: () => refreshed = true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No rides nearby right now'), findsWidgets);
      expect(find.byType(EmptyState), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh rides'));
      expect(refreshed, isTrue);
      await tester.tap(find.text('Offer a ride'));
      expect(offered, isTrue);
    });

    testWidgets('shows loading skeleton and offline banner', (tester) async {
      await tester.pumpWidget(wrapSheet(items: const [], isLoading: true));
      await tester.pump();
      expect(find.byType(SkeletonBox), findsWidgets);

      await tester.pumpWidget(wrapSheet(items: const [], refreshFailed: true));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not refresh rides. You may be offline.'),
        findsOneWidget,
      );
    });
  });
}
