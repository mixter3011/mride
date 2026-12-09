import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/injection.dart';

abstract class HistoryState {}

class HistoryInitial extends HistoryState {}

class HistoryLoading extends HistoryState {}

class HistoryLoaded extends HistoryState {
  final List<RideData> createdRides;
  final List<RideData> joinedRides;
  final String currentUserId;

  HistoryLoaded({
    required this.createdRides,
    required this.joinedRides,
    required this.currentUserId,
  });
}

class HistoryError extends HistoryState {
  final String message;

  HistoryError(this.message);
}

class HistoryCubit extends Cubit<HistoryState> {
  final RideService _rideService;
  final UserRepository _userRepository = getIt<UserRepository>();

  HistoryCubit(this._rideService) : super(HistoryInitial());

  Future<void> loadMyRides() async {
    try {
      emit(HistoryLoading());

      final allRides = await _rideService.getMyRides();
      final user = await _userRepository.getUserProfile();

      final createdRides = <RideData>[];
      final joinedRides = <RideData>[];

      for (final ride in allRides) {
        if (ride.ride.userId.toString() == user.id) {
          createdRides.add(ride);
        } else {
          joinedRides.add(ride);
        }
      }

      emit(
        HistoryLoaded(
          createdRides: createdRides,
          joinedRides: joinedRides,
          currentUserId: user.id,
        ),
      );
    } catch (e) {
      emit(HistoryError('Failed to load ride history: $e'));
    }
  }

  Future<void> leaveRide(int rideId) async {
    try {
      final success = await _rideService.leaveRide(rideId);
      if (success) {
        await loadMyRides();
      }
    } catch (e) {
      emit(HistoryError('Failed to leave ride: $e'));
    }
  }
}
