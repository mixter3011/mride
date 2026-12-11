import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/location_cache.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/location_search/domain/place_item.dart';

enum CreateRideStep { route, details, review, success }

enum CreateRideFailureKind {
  driverNotVerified,
  avatarRequired,
  emailVerificationRequired,
  offline,
  generic,
}

class CreateRideFailure {
  const CreateRideFailure({required this.kind, required this.message});

  final CreateRideFailureKind kind;
  final String message;
}

typedef DistanceFetcher =
    Future<DistanceInfo?> Function(String origin, String destination);

const List<({String apiKey, String shortLabel})> kWeekdayOptions = [
  (apiKey: 'monday', shortLabel: 'Mon'),
  (apiKey: 'tuesday', shortLabel: 'Tue'),
  (apiKey: 'wednesday', shortLabel: 'Wed'),
  (apiKey: 'thursday', shortLabel: 'Thu'),
  (apiKey: 'friday', shortLabel: 'Fri'),
  (apiKey: 'saturday', shortLabel: 'Sat'),
  (apiKey: 'sunday', shortLabel: 'Sun'),
];

class CreateRideState {
  const CreateRideState({
    this.step = CreateRideStep.route,
    this.pickup,
    this.destination,
    required this.departureTime,
    this.repeatEnabled = false,
    this.recurringDays = const {
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
    },
    this.seats = 3,
    this.priceText = '',
    this.carModel = '',
    this.carNumber = '',
    this.routePoints = const [],
    this.routeIsFallback = false,
    this.distanceText,
    this.durationText,
    this.isLoadingPreview = false,
    this.isSubmitting = false,
    this.validationError,
    this.failure,
    this.createdRecurring = false,
    this.createdSubscriptionId,
  });

  final CreateRideStep step;
  final PlaceItem? pickup;
  final PlaceItem? destination;
  final DateTime departureTime;
  final bool repeatEnabled;
  final Set<String> recurringDays;
  final int seats;
  final String priceText;
  final String carModel;
  final String carNumber;
  final List<LatLng> routePoints;
  final bool routeIsFallback;
  final String? distanceText;
  final String? durationText;
  final bool isLoadingPreview;
  final bool isSubmitting;
  final String? validationError;
  final CreateRideFailure? failure;
  final bool createdRecurring;
  final int? createdSubscriptionId;

  bool get hasRoute => pickup != null && destination != null;

  double? get parsedPrice {
    final trimmed = priceText.trim();
    if (trimmed.isEmpty) return 0;
    return double.tryParse(trimmed);
  }

  String get repeatSummary {
    if (!repeatEnabled || recurringDays.isEmpty) return 'One-time';
    const weekdays = {'monday', 'tuesday', 'wednesday', 'thursday', 'friday'};
    if (recurringDays.length == 5 && recurringDays.containsAll(weekdays)) {
      return 'Mon–Fri';
    }
    if (recurringDays.length == 7) return 'Every day';
    return kWeekdayOptions
        .where((d) => recurringDays.contains(d.apiKey))
        .map((d) => d.shortLabel)
        .join(', ');
  }

  String? get routeMetricsSummary {
    if (distanceText != null && durationText != null) {
      return '$distanceText • $durationText';
    }
    return distanceText ?? durationText;
  }

  CreateRideState copyWith({
    CreateRideStep? step,
    PlaceItem? pickup,
    bool clearPickup = false,
    PlaceItem? destination,
    bool clearDestination = false,
    DateTime? departureTime,
    bool? repeatEnabled,
    Set<String>? recurringDays,
    int? seats,
    String? priceText,
    String? carModel,
    String? carNumber,
    List<LatLng>? routePoints,
    bool? routeIsFallback,
    String? distanceText,
    String? durationText,
    bool clearMetrics = false,
    bool? isLoadingPreview,
    bool? isSubmitting,
    String? validationError,
    bool clearValidationError = false,
    CreateRideFailure? failure,
    bool clearFailure = false,
    bool? createdRecurring,
    int? createdSubscriptionId,
    bool clearCreatedSubscriptionId = false,
  }) {
    return CreateRideState(
      step: step ?? this.step,
      pickup: clearPickup ? null : (pickup ?? this.pickup),
      destination: clearDestination ? null : (destination ?? this.destination),
      departureTime: departureTime ?? this.departureTime,
      repeatEnabled: repeatEnabled ?? this.repeatEnabled,
      recurringDays: recurringDays ?? this.recurringDays,
      seats: seats ?? this.seats,
      priceText: priceText ?? this.priceText,
      carModel: carModel ?? this.carModel,
      carNumber: carNumber ?? this.carNumber,
      routePoints: routePoints ?? this.routePoints,
      routeIsFallback: routeIsFallback ?? this.routeIsFallback,
      distanceText: clearMetrics ? null : (distanceText ?? this.distanceText),
      durationText: clearMetrics ? null : (durationText ?? this.durationText),
      isLoadingPreview: isLoadingPreview ?? this.isLoadingPreview,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      validationError: clearValidationError
          ? null
          : (validationError ?? this.validationError),
      failure: clearFailure ? null : (failure ?? this.failure),
      createdRecurring: createdRecurring ?? this.createdRecurring,
      createdSubscriptionId: clearCreatedSubscriptionId
          ? null
          : (createdSubscriptionId ?? this.createdSubscriptionId),
    );
  }
}

class CreateRideCubit extends Cubit<CreateRideState> {
  CreateRideCubit({
    required RideService rideService,
    required SubscriptionService subscriptionService,
    RoutePolylineCache? routeCache,
    DistanceFetcher? distanceFetcher,
    DateTime? initialDepartureTime,
  }) : _rideService = rideService,
       _subscriptionService = subscriptionService,
       _routeCache = routeCache,
       _distanceFetcher = distanceFetcher,
       super(
         CreateRideState(
           departureTime: initialDepartureTime ?? _defaultDepartureTime(),
         ),
       );

  final RideService _rideService;
  final SubscriptionService _subscriptionService;
  final RoutePolylineCache? _routeCache;
  final DistanceFetcher? _distanceFetcher;
  int _previewToken = 0;

  static DateTime _defaultDepartureTime() {
    final now = DateTime.now();
    final tomorrowMorning = DateTime(now.year, now.month, now.day + 1, 8, 20);
    return tomorrowMorning;
  }

  Future<void> setRoute({
    required PlaceItem pickup,
    required PlaceItem destination,
    bool advanceToDetails = true,
  }) async {
    final sameAddress =
        pickup.searchQueryText.trim().toLowerCase() ==
        destination.searchQueryText.trim().toLowerCase();
    if (sameAddress) {
      emit(
        state.copyWith(
          pickup: pickup,
          destination: destination,
          validationError: 'Pickup and destination must be different.',
          clearFailure: true,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        pickup: pickup,
        destination: destination,
        step: advanceToDetails ? CreateRideStep.details : state.step,
        isLoadingPreview: true,
        clearValidationError: true,
        clearFailure: true,
        clearMetrics: true,
      ),
    );

    final token = ++_previewToken;
    List<LatLng> points = const [];
    var isFallback = false;
    DistanceInfo? distanceInfo;

    final futures = <Future<void>>[];

    if (_routeCache != null &&
        pickup.hasCoordinates &&
        destination.hasCoordinates) {
      futures.add(
        _routeCache.getRoute(pickup.latLng!, destination.latLng!).then((res) {
          points = res.points;
          isFallback = res.isFallback;
        }),
      );
    }

    if (_distanceFetcher != null) {
      futures.add(
        _distanceFetcher(
          pickup.searchQueryText,
          destination.searchQueryText,
        ).then((info) => distanceInfo = info).catchError((_) => null),
      );
    }

    await Future.wait(futures);
    if (isClosed || token != _previewToken) return;

    emit(
      state.copyWith(
        routePoints: points,
        routeIsFallback: isFallback,
        distanceText: distanceInfo?.distance,
        durationText: distanceInfo?.duration,
        isLoadingPreview: false,
      ),
    );
  }

  void goToStep(CreateRideStep step) {
    emit(
      state.copyWith(
        step: step,
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  void setDepartureTime(DateTime time) {
    emit(
      state.copyWith(
        departureTime: time,
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  void setRepeatEnabled(bool enabled) {
    emit(
      state.copyWith(
        repeatEnabled: enabled,
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  void toggleRecurringDay(String dayApiKey) {
    final next = Set<String>.from(state.recurringDays);
    if (next.contains(dayApiKey)) {
      next.remove(dayApiKey);
    } else {
      next.add(dayApiKey);
    }
    emit(
      state.copyWith(
        recurringDays: next,
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  void setSeats(int seats) {
    emit(
      state.copyWith(
        seats: seats.clamp(1, 8),
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  void setPriceText(String value) {
    emit(
      state.copyWith(
        priceText: value,
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  void setCarModel(String value) {
    emit(
      state.copyWith(
        carModel: value,
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  void setCarNumber(String value) {
    emit(
      state.copyWith(
        carNumber: value.toUpperCase(),
        clearValidationError: true,
        clearFailure: true,
      ),
    );
  }

  /// Validates the details step and advances to the Review step when valid.
  bool proceedToReview() {
    final error = _validate();
    if (error != null) {
      emit(state.copyWith(validationError: error, clearFailure: true));
      return false;
    }
    emit(
      state.copyWith(
        step: CreateRideStep.review,
        clearValidationError: true,
        clearFailure: true,
      ),
    );
    return true;
  }

  String? _validate() {
    final pickup = state.pickup;
    final dest = state.destination;
    if (pickup == null || dest == null) {
      return 'Select both pickup and destination.';
    }
    if (pickup.searchQueryText.trim().length < 3 ||
        dest.searchQueryText.trim().length < 3) {
      return 'Enter full pickup and destination addresses.';
    }
    if (pickup.searchQueryText.trim().toLowerCase() ==
        dest.searchQueryText.trim().toLowerCase()) {
      return 'Pickup and destination must be different.';
    }
    if (state.repeatEnabled && state.recurringDays.isEmpty) {
      return 'Select at least one day for a recurring ride.';
    }
    if (!state.repeatEnabled && state.departureTime.isBefore(DateTime.now())) {
      return 'Choose a departure time in the future.';
    }
    if (state.seats < 1 || state.seats > 8) {
      return 'Seats must be between 1 and 8.';
    }
    final price = state.parsedPrice;
    if (price == null || price < 0) {
      return 'Enter a valid price per seat in ₹.';
    }
    final model = state.carModel.trim();
    if (model.isEmpty || model.length > 50) {
      return 'Enter your vehicle make and model.';
    }
    final plate = state.carNumber.trim();
    if (plate.isEmpty || plate.length > 20) {
      return 'Enter your vehicle registration number.';
    }
    return null;
  }

  Future<bool> publish() async {
    final validation = _validate();
    if (validation != null) {
      emit(state.copyWith(validationError: validation, clearFailure: true));
      return false;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        clearValidationError: true,
        clearFailure: true,
      ),
    );

    final pickup = state.pickup!;
    final dest = state.destination!;
    final price = state.parsedPrice ?? 0.0;
    final model = state.carModel.trim();
    final plate = state.carNumber.trim().toUpperCase();

    try {
      if (state.repeatEnabled) {
        final hh = state.departureTime.hour.toString().padLeft(2, '0');
        final mm = state.departureTime.minute.toString().padLeft(2, '0');
        final rawTitle = '${pickup.displayTitle} → ${dest.displayTitle}';
        final title = rawTitle.length > 100
            ? rawTitle.substring(0, 100)
            : rawTitle;
        final orderedDays = kWeekdayOptions
            .where((d) => state.recurringDays.contains(d.apiKey))
            .map((d) => d.apiKey)
            .toList(growable: false);

        final created = await _subscriptionService.createSubscription(
          title: title,
          description: '',
          carNumber: plate,
          carModel: model,
          passengerCount: state.seats,
          price: price,
          fromLocation: pickup.searchQueryText,
          toLocation: dest.searchQueryText,
          departureTime: '$hh:$mm',
          recurringDays: orderedDays,
          startDate: state.departureTime,
          maxSubscribers: state.seats,
          notificationTime: 15,
        );

        if (!isClosed) {
          emit(
            state.copyWith(
              step: CreateRideStep.success,
              isSubmitting: false,
              createdRecurring: true,
              createdSubscriptionId: created.subscription.id,
              clearFailure: true,
            ),
          );
        }
        return true;
      } else {
        final ok = await _rideService.createRide(
          carNumber: plate,
          carModel: model,
          passengerCount: state.seats,
          price: price,
          fromLocation: pickup.searchQueryText,
          toLocation: dest.searchQueryText,
          departureTime: state.departureTime,
          idempotencyKey: generatePlacesSessionToken(),
        );
        if (!ok) {
          throw const RideApiException(
            message: 'Could not publish this ride. Please try again.',
          );
        }
        if (!isClosed) {
          emit(
            state.copyWith(
              step: CreateRideStep.success,
              isSubmitting: false,
              createdRecurring: false,
              clearCreatedSubscriptionId: true,
              clearFailure: true,
            ),
          );
        }
        return true;
      }
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(isSubmitting: false, failure: _mapFailure(e)));
      }
      return false;
    }
  }

  CreateRideFailure _mapFailure(Object error) {
    if (error is RideApiException) {
      if (error.isOffline) {
        return const CreateRideFailure(
          kind: CreateRideFailureKind.offline,
          message: 'You are offline. Reconnect to book or message.',
        );
      }
      switch (error.code) {
        case 'driver_not_verified':
          return const CreateRideFailure(
            kind: CreateRideFailureKind.driverNotVerified,
            message:
                'Verify your driver documents (licence, registration, and insurance) before offering rides.',
          );
        case 'avatar_required':
          return const CreateRideFailure(
            kind: CreateRideFailureKind.avatarRequired,
            message:
                'Add a profile photo so co-travellers can recognise you before offering rides.',
          );
        case 'email_verification_required':
          return const CreateRideFailure(
            kind: CreateRideFailureKind.emailVerificationRequired,
            message:
                'Verify your institute email address before offering a ride.',
          );
      }
      return CreateRideFailure(
        kind: CreateRideFailureKind.generic,
        message: error.message,
      );
    }

    final text = error.toString().toLowerCase();
    if (text.contains('driver_not_verified')) {
      return const CreateRideFailure(
        kind: CreateRideFailureKind.driverNotVerified,
        message:
            'Verify your driver documents (licence, registration, and insurance) before offering rides.',
      );
    }
    if (text.contains('avatar_required')) {
      return const CreateRideFailure(
        kind: CreateRideFailureKind.avatarRequired,
        message:
            'Add a profile photo so co-travellers can recognise you before offering rides.',
      );
    }
    if (text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('offline')) {
      return const CreateRideFailure(
        kind: CreateRideFailureKind.offline,
        message: 'You are offline. Reconnect to book or message.',
      );
    }
    return const CreateRideFailure(
      kind: CreateRideFailureKind.generic,
      message: 'Could not publish your ride right now. Please try again.',
    );
  }

  void reset() {
    emit(CreateRideState(departureTime: _defaultDepartureTime()));
  }
}
