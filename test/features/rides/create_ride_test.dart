import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location_cache.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/features/rides/presentation/bloc/create_ride_cubit.dart';
import 'package:mride/features/rides/presentation/components/ride_offer_form.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _FakeRideService extends RideService {
  _FakeRideService({this.createError});

  Object? createError;
  int createCalls = 0;
  String? lastIdempotencyKey;
  double? lastPrice;

  @override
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
    createCalls++;
    lastIdempotencyKey = idempotencyKey;
    lastPrice = price;
    if (createError != null) throw createError!;
    return true;
  }
}

class _FakeSubscriptionService extends SubscriptionService {
  int createCalls = 0;
  List<String>? lastDays;
  String? lastDepartureTime;

  @override
  Future<SubscriptionResp> createSubscription({
    required String title,
    required String description,
    required String carNumber,
    required String carModel,
    required int passengerCount,
    required double price,
    required String fromLocation,
    required String toLocation,
    required String departureTime,
    required List<String> recurringDays,
    required DateTime startDate,
    DateTime? endDate,
    required int maxSubscribers,
    required int notificationTime,
  }) async {
    createCalls++;
    lastDays = recurringDays;
    lastDepartureTime = departureTime;
    final now = DateTime.now();
    return SubscriptionResp(
      subscription: RideSubscription(
        id: 88,
        userId: 7,
        title: title,
        description: description,
        carNumber: carNumber,
        carModel: carModel,
        passengerCount: passengerCount,
        price: price,
        fromLocation: fromLocation,
        toLocation: toLocation,
        fromLatitude: 28.45,
        fromLongitude: 77.28,
        toLatitude: 28.46,
        toLongitude: 77.29,
        departureTime: departureTime,
        recurringDays: recurringDays,
        startDate: startDate,
        status: 'active',
        maxSubscribers: maxSubscribers,
        notificationTime: notificationTime,
        createdAt: now,
        updatedAt: now,
      ),
      driver: SubscriptionDriver(
        id: 7,
        fullName: 'Dr. Meera Nair',
        email: 'meera@mriu.edu.in',
        phone: '+911234567890',
        phoneVerified: true,
      ),
      subscribers: const [],
      availableSlots: passengerCount,
      isSubscribed: false,
      subscriberCount: 0,
    );
  }
}

const _pickup = PlaceItem(
  label: 'Sector 31',
  address: 'Sector 31, Faridabad',
  latitude: 28.45,
  longitude: 77.28,
  source: PlaceSource.saved,
);

const _dest = PlaceItem(
  label: 'MRIIRS Gate 1',
  address: 'MRIIRS Gate 1, Sector 43',
  latitude: 28.46,
  longitude: 77.29,
  source: PlaceSource.campus,
);

void main() {
  group('CreateRideCubit', () {
    test(
      'computes route preview, validates, and creates a one-off ride or recurring subscription',
      () async {
        final rideService = _FakeRideService();
        final subService = _FakeSubscriptionService();
        final routeCache = RoutePolylineCache(
          fetcher: (o, d) async => [o, const LatLng(28.455, 77.285), d],
        );

        final cubit = CreateRideCubit(
          rideService: rideService,
          subscriptionService: subService,
          routeCache: routeCache,
          distanceFetcher: (_, _) async => DistanceInfo(
            distance: '9.4 km',
            duration: '18 min',
            distanceValue: 9400,
            durationValue: 1080,
          ),
        );
        addTearDown(cubit.close);

        await cubit.setRoute(pickup: _pickup, destination: _dest);
        expect(cubit.state.step, CreateRideStep.details);
        expect(cubit.state.routePoints.length, 3);
        expect(cubit.state.routeMetricsSummary, '9.4 km • 18 min');

        // Missing vehicle details fails validation
        expect(cubit.proceedToReview(), isFalse);
        expect(cubit.state.validationError, isNotNull);

        cubit.setSeats(3);
        cubit.setPriceText('45');
        cubit.setCarModel('Honda City');
        cubit.setCarNumber('HR51BX4821');
        expect(cubit.proceedToReview(), isTrue);
        expect(cubit.state.step, CreateRideStep.review);

        // One-off ride creation
        expect(await cubit.publish(), isTrue);
        expect(rideService.createCalls, 1);
        expect(rideService.lastPrice, 45);
        expect(rideService.lastIdempotencyKey, isNotNull);
        expect(cubit.state.step, CreateRideStep.success);
        expect(cubit.state.createdRecurring, isFalse);

        // Repeat ON -> creates a subscription with its chat room
        cubit.reset();
        await cubit.setRoute(pickup: _pickup, destination: _dest);
        cubit.setRepeatEnabled(true);
        cubit.setPriceText('40');
        cubit.setCarModel('Honda City');
        cubit.setCarNumber('HR51BX4821');
        expect(cubit.proceedToReview(), isTrue);
        expect(await cubit.publish(), isTrue);

        expect(subService.createCalls, 1);
        expect(subService.lastDays, [
          'monday',
          'tuesday',
          'wednesday',
          'thursday',
          'friday',
        ]);
        expect(cubit.state.createdRecurring, isTrue);
        expect(cubit.state.createdSubscriptionId, 88);
      },
    );

    test(
      'maps 403 driver_not_verified and 403 avatar_required cleanly',
      () async {
        final rideService = _FakeRideService(
          createError: const RideApiException(
            code: 'driver_not_verified',
            statusCode: 403,
            message: 'Verification needed',
          ),
        );
        final cubit = CreateRideCubit(
          rideService: rideService,
          subscriptionService: _FakeSubscriptionService(),
        );
        addTearDown(cubit.close);

        await cubit.setRoute(pickup: _pickup, destination: _dest);
        cubit.setCarModel('Honda City');
        cubit.setCarNumber('HR51BX4821');
        cubit.proceedToReview();

        expect(await cubit.publish(), isFalse);
        expect(
          cubit.state.failure?.kind,
          CreateRideFailureKind.driverNotVerified,
        );

        rideService.createError = const RideApiException(
          code: 'avatar_required',
          statusCode: 403,
          message: 'Avatar needed',
        );
        expect(await cubit.publish(), isFalse);
        expect(cubit.state.failure?.kind, CreateRideFailureKind.avatarRequired);
      },
    );
  });

  group('RideOfferForm widget', () {
    testWidgets(
      'price keyboard can dismiss with the visible or keyboard Done action',
      (tester) async {
        final cubit = CreateRideCubit(
          rideService: _FakeRideService(),
          subscriptionService: _FakeSubscriptionService(),
        );
        addTearDown(cubit.close);
        await cubit.setRoute(pickup: _pickup, destination: _dest);
        await tester.pumpWidget(
          ShadApp(
            theme: lightShadTheme,
            home: Scaffold(body: RideOfferForm(cubit: cubit)),
          ),
        );
        await tester.pumpAndSettle();

        final price = find.byType(TextField);
        await tester.scrollUntilVisible(
          price,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(price, '45.50');
        await tester.pumpAndSettle();
        final focus = tester.widget<TextField>(price).focusNode!;
        expect(focus.hasFocus, isTrue);
        expect(cubit.state.priceText, '45.50');
        await tester.tap(find.byTooltip('Done'));
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isFalse);

        await tester.showKeyboard(price);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isFalse);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );

    testWidgets(
      'renders Stitch details, review, error card and success without Fair split or Colour',
      (tester) async {
        final rideService = _FakeRideService(
          createError: const RideApiException(
            code: 'driver_not_verified',
            statusCode: 403,
            message: 'Driver not verified',
          ),
        );
        final cubit = CreateRideCubit(
          rideService: rideService,
          subscriptionService: _FakeSubscriptionService(),
          distanceFetcher: (_, _) async => DistanceInfo(
            distance: '9.4 km',
            duration: '18 min',
            distanceValue: 9400,
            durationValue: 1080,
          ),
        );
        addTearDown(cubit.close);

        await cubit.setRoute(pickup: _pickup, destination: _dest);
        cubit.setPriceText('45');
        cubit.setCarModel('Honda City');
        cubit.setCarNumber('HR51BX4821');

        await tester.pumpWidget(
          ShadApp(
            theme: lightShadTheme,
            darkTheme: darkShadTheme,
            themeMode: ThemeMode.dark,
            home: Scaffold(
              body: Stack(children: [RideOfferForm(cubit: cubit)]),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Offer a ride'), findsOneWidget);
        expect(find.text('9.4 km • 18 min'), findsWidgets);
        expect(find.text('Fair split'), findsNothing);
        expect(find.text('Colour'), findsNothing);

        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Review ride'));
        await tester.pumpAndSettle();

        expect(find.text('Review your ride'), findsOneWidget);
        await tester.tap(find.text('Publish ride'));
        await tester.pumpAndSettle();

        expect(find.byType(ErrorState), findsOneWidget);
        expect(find.text('Driver verification required'), findsOneWidget);

        // Clear error and succeed
        rideService.createError = null;
        await cubit.publish();
        await tester.pumpAndSettle();
        expect(find.text('Ride published'), findsOneWidget);
      },
    );
  });
}
