import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';

enum RideDetailVariant {
  notJoined,
  joined,
  driver,
  full,
  completed,
  cancelled,
  expired,
}

abstract class RideDetailState {}

class RideDetailLoading extends RideDetailState {}

class RideDetailNotFound extends RideDetailState {
  RideDetailNotFound(this.rideId);
  final int rideId;
}

class RideDetailError extends RideDetailState {
  RideDetailError(this.message);
  final String message;
}

class RideDetailLoaded extends RideDetailState {
  RideDetailLoaded({
    required this.rideData,
    required this.currentUserId,
    required this.variant,
    this.verification,
    this.routePoints = const [],
    this.routeIsFallback = false,
    this.isBusy = false,
    this.actionError,
    this.actionMessage,
    this.wasCancelledByDriver = false,
  });

  final RideData rideData;
  final String currentUserId;
  final RideDetailVariant variant;
  final DriverVerificationSummary? verification;
  final List<LatLng> routePoints;
  final bool routeIsFallback;
  final bool isBusy;
  final String? actionError;
  final String? actionMessage;
  final bool wasCancelledByDriver;

  bool get isParticipant =>
      variant == RideDetailVariant.driver ||
      variant == RideDetailVariant.joined ||
      rideData.ride.userId.toString() == currentUserId ||
      rideData.myRole == 'driver' ||
      rideData.myRole == 'passenger' ||
      rideData.joinedUsers.any((u) => u.id.toString() == currentUserId);

  bool get isTerminal =>
      variant == RideDetailVariant.completed ||
      variant == RideDetailVariant.cancelled ||
      variant == RideDetailVariant.expired;

  /// Vehicle model preferring the verified/linked summary when present.
  String get displayVehicleModel {
    final fromSummary = verification?.vehicleModel?.trim();
    if (fromSummary != null && fromSummary.isNotEmpty) return fromSummary;
    return rideData.ride.carModel;
  }

  /// Displays `masked_plate` verbatim from the API for passengers, or the
  /// driver's own plate when viewing their own ride. Never computes a mask on
  /// the client.
  String? get displayPlate {
    if (variant == RideDetailVariant.driver) {
      final plate = rideData.ride.carNumber.trim();
      return plate.isEmpty ? null : plate;
    }
    final masked = verification?.maskedPlate?.trim();
    return (masked != null && masked.isNotEmpty) ? masked : null;
  }

  /// Shows "Verified driver" ONLY when the backend explicitly reports verified.
  bool get showVerifiedDriver => verification?.verified == true;

  RideDetailLoaded copyWith({
    RideData? rideData,
    RideDetailVariant? variant,
    DriverVerificationSummary? verification,
    bool clearVerification = false,
    List<LatLng>? routePoints,
    bool? routeIsFallback,
    bool? isBusy,
    String? actionError,
    bool clearActionError = false,
    String? actionMessage,
    bool clearActionMessage = false,
    bool? wasCancelledByDriver,
  }) {
    return RideDetailLoaded(
      rideData: rideData ?? this.rideData,
      currentUserId: currentUserId,
      variant: variant ?? this.variant,
      verification: clearVerification
          ? null
          : (verification ?? this.verification),
      routePoints: routePoints ?? this.routePoints,
      routeIsFallback: routeIsFallback ?? this.routeIsFallback,
      isBusy: isBusy ?? this.isBusy,
      actionError: clearActionError ? null : (actionError ?? this.actionError),
      actionMessage: clearActionMessage
          ? null
          : (actionMessage ?? this.actionMessage),
      wasCancelledByDriver: wasCancelledByDriver ?? this.wasCancelledByDriver,
    );
  }
}

RideDetailVariant resolveRideDetailVariant({
  required RideData rideData,
  required String currentUserId,
  required bool callerJoinedOverride,
}) {
  final status = rideData.ride.status.toLowerCase();
  if (status == 'completed') return RideDetailVariant.completed;
  if (status == 'cancelled' || status == 'canceled' || status == 'deleted') {
    return RideDetailVariant.cancelled;
  }
  if (status == 'expired') return RideDetailVariant.expired;

  final isDriver =
      rideData.myRole == 'driver' ||
      rideData.ride.userId.toString() == currentUserId;
  if (isDriver) return RideDetailVariant.driver;

  final isJoined =
      callerJoinedOverride ||
      rideData.myRole == 'passenger' ||
      rideData.joinedUsers.any((u) => u.id.toString() == currentUserId);
  if (isJoined) return RideDetailVariant.joined;

  if (rideData.availableSeats <= 0) return RideDetailVariant.full;
  return RideDetailVariant.notJoined;
}

class RideDetailCubit extends Cubit<RideDetailState> {
  RideDetailCubit({
    required int rideId,
    required RideService rideService,
    required UserRepository userRepository,
    RoutePolylineCache? routeCache,
    RideData? initialRide,
  }) : _rideId = rideId,
       _rideService = rideService,
       _userRepository = userRepository,
       _routeCache = routeCache,
       _initialRide = initialRide,
       super(RideDetailLoading());

  final int _rideId;
  final RideService _rideService;
  final UserRepository _userRepository;
  final RoutePolylineCache? _routeCache;
  RideData? _initialRide;

  Future<void> load({bool preferNetwork = false}) async {
    emit(RideDetailLoading());

    try {
      final user = await _userRepository.getUserProfile();
      RideData? rideData = preferNetwork ? null : _initialRide;
      var callerJoined = false;

      if (rideData == null) {
        rideData = await _rideService.findRideById(_rideId);
      } else {
        // Also check whether the caller has joined this ride via /rides/my
        // when the card didn't carry joined_users/my_role.
        if (rideData.myRole == null &&
            rideData.ride.userId.toString() != user.id &&
            !rideData.joinedUsers.any((u) => u.id.toString() == user.id)) {
          try {
            final mine = await _rideService.getMyRides();
            for (final m in mine) {
              if (m.ride.id == _rideId) {
                rideData = m;
                callerJoined = true;
                break;
              }
            }
          } catch (_) {}
        }
      }

      if (isClosed) return;
      if (rideData == null) {
        emit(RideDetailNotFound(_rideId));
        return;
      }

      _initialRide = rideData;
      final variant = resolveRideDetailVariant(
        rideData: rideData,
        currentUserId: user.id,
        callerJoinedOverride: callerJoined,
      );

      final loaded = RideDetailLoaded(
        rideData: rideData,
        currentUserId: user.id,
        variant: variant,
      );
      emit(loaded);

      await Future.wait([
        _loadRoute(rideData),
        if (variant == RideDetailVariant.joined) _loadVerification(rideData),
      ]);
    } catch (e) {
      if (!isClosed) {
        emit(RideDetailError(_friendlyError(e)));
      }
    }
  }

  Future<void> _loadRoute(RideData rideData) async {
    final cache = _routeCache;
    if (cache == null) return;
    final origin = LatLng(
      rideData.ride.fromLatitude,
      rideData.ride.fromLongitude,
    );
    final dest = LatLng(rideData.ride.toLatitude, rideData.ride.toLongitude);
    final result = await cache.getRoute(origin, dest);
    final current = state;
    if (isClosed || current is! RideDetailLoaded) return;
    emit(
      current.copyWith(
        routePoints: result.points,
        routeIsFallback: result.isFallback,
      ),
    );
  }

  Future<void> _loadVerification(RideData rideData) async {
    final summary = await _rideService.getDriverVerification(rideData.ride.id);
    final current = state;
    if (isClosed || current is! RideDetailLoaded) return;
    emit(current.copyWith(verification: summary));
  }

  Future<bool> joinRide() async {
    final current = state;
    if (current is! RideDetailLoaded || current.isBusy) return false;
    emit(
      current.copyWith(
        isBusy: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    try {
      final ok = await _rideService.joinRide(
        _rideId,
        idempotencyKey: generatePlacesSessionToken(),
      );
      if (!ok) {
        throw const RideApiException(message: 'Could not join this ride.');
      }
      final refreshed = await _rideService.findRideById(_rideId);
      final updatedRide = refreshed ?? current.rideData;
      final updatedVariant = resolveRideDetailVariant(
        rideData: updatedRide,
        currentUserId: current.currentUserId,
        callerJoinedOverride: true,
      );
      if (!isClosed) {
        emit(
          current.copyWith(
            rideData: updatedRide,
            variant: updatedVariant,
            isBusy: false,
            actionMessage: 'Seat reserved.',
          ),
        );
      }
      await _loadVerification(updatedRide);
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(current.copyWith(isBusy: false, actionError: _friendlyError(e)));
      }
      return false;
    }
  }

  Future<bool> leaveRide() async {
    final current = state;
    if (current is! RideDetailLoaded || current.isBusy) return false;
    emit(
      current.copyWith(
        isBusy: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    try {
      final ok = await _rideService.leaveRide(
        _rideId,
        idempotencyKey: generatePlacesSessionToken(),
      );
      if (!ok) {
        throw const RideApiException(message: 'Could not leave this ride.');
      }
      final refreshed = await _rideService.findRideById(_rideId);
      final updatedRide = refreshed ?? current.rideData;
      final nextVariant = updatedRide.availableSeats <= 0
          ? RideDetailVariant.full
          : RideDetailVariant.notJoined;
      if (!isClosed) {
        emit(
          current.copyWith(
            rideData: updatedRide,
            variant: nextVariant,
            clearVerification: true,
            isBusy: false,
            actionMessage: 'You left this ride.',
          ),
        );
      }
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(current.copyWith(isBusy: false, actionError: _friendlyError(e)));
      }
      return false;
    }
  }

  Future<bool> startRide() async {
    final current = state;
    if (current is! RideDetailLoaded || current.isBusy) return false;
    emit(
      current.copyWith(
        isBusy: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    try {
      final ok = await _rideService.startRide(_rideId);
      if (!ok) throw const RideApiException(message: 'Could not start ride.');
      final refreshed = await _rideService.findRideById(_rideId);
      if (!isClosed) {
        emit(
          current.copyWith(
            rideData: refreshed ?? _withStatus(current.rideData, 'started'),
            isBusy: false,
            actionMessage: 'Ride started.',
          ),
        );
      }
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(current.copyWith(isBusy: false, actionError: _friendlyError(e)));
      }
      return false;
    }
  }

  Future<bool> completeRide() async {
    final current = state;
    if (current is! RideDetailLoaded || current.isBusy) return false;
    emit(
      current.copyWith(
        isBusy: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    try {
      final ok = await _rideService.completeRide(_rideId);
      if (!ok) {
        throw const RideApiException(message: 'Could not complete ride.');
      }
      if (!isClosed) {
        emit(
          current.copyWith(
            rideData: _withStatus(current.rideData, 'completed'),
            variant: RideDetailVariant.completed,
            isBusy: false,
            actionMessage: 'Ride marked as completed.',
          ),
        );
      }
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(current.copyWith(isBusy: false, actionError: _friendlyError(e)));
      }
      return false;
    }
  }

  Future<bool> cancelRide() async {
    final current = state;
    if (current is! RideDetailLoaded || current.isBusy) return false;
    emit(
      current.copyWith(
        isBusy: true,
        clearActionError: true,
        clearActionMessage: true,
      ),
    );

    try {
      final ok = await _rideService.deleteRide(_rideId);
      if (!ok) {
        throw const RideApiException(message: 'Could not cancel ride.');
      }
      if (!isClosed) {
        emit(
          current.copyWith(
            rideData: _withStatus(current.rideData, 'cancelled'),
            variant: RideDetailVariant.cancelled,
            isBusy: false,
            wasCancelledByDriver: true,
            actionMessage: 'Ride cancelled.',
          ),
        );
      }
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(current.copyWith(isBusy: false, actionError: _friendlyError(e)));
      }
      return false;
    }
  }

  RideData _withStatus(RideData source, String status) {
    final r = source.ride;
    return RideData(
      ride: Ride(
        id: r.id,
        userId: r.userId,
        carNumber: r.carNumber,
        carModel: r.carModel,
        passengerCount: r.passengerCount,
        price: r.price,
        fromLocation: r.fromLocation,
        toLocation: r.toLocation,
        fromLatitude: r.fromLatitude,
        fromLongitude: r.fromLongitude,
        toLatitude: r.toLatitude,
        toLongitude: r.toLongitude,
        departureTime: r.departureTime,
        status: status,
        createdAt: r.createdAt,
        updatedAt: DateTime.now(),
      ),
      driver: source.driver,
      joinedUsers: source.joinedUsers,
      availableSeats: source.availableSeats,
      hasPassengers: source.hasPassengers,
      headingDeg: source.headingDeg,
      distanceM: source.distanceM,
      myRole: source.myRole,
    );
  }

  String _friendlyError(Object error) {
    if (error is RideApiException) {
      if (error.isOffline) {
        return 'You are offline. Reconnect to book or message.';
      }
      if (error.code == 'avatar_required') {
        return 'Add a profile photo from Profile before joining this ride.';
      }
      if (error.code == 'email_verification_required') {
        return 'Verify your institute email before joining this ride.';
      }
      return error.message;
    }
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('offline')) {
      return 'You are offline. Reconnect to book or message.';
    }
    return 'Could not complete this request right now. Please try again.';
  }
}
