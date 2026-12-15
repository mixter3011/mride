import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/injection.dart';

enum MyRidesTab { created, joined, history }

enum RideHistoryRole {
  created('created', 'Created'),
  joined('joined', 'Joined');

  const RideHistoryRole(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum RideHistoryStatusFilter {
  all('', 'All'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled'),
  expired('expired', 'Expired');

  const RideHistoryStatusFilter(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

abstract class HistoryState {}

class HistoryInitial extends HistoryState {}

class HistoryLoading extends HistoryState {}

class HistoryLoaded extends HistoryState {
  final List<RideData> createdRides;
  final List<RideData> joinedRides;
  final String currentUserId;
  final MyRidesTab activeTab;
  final RideHistoryRole historyRole;
  final RideHistoryStatusFilter historyStatus;
  final List<RideHistoryItem> historyRides;
  final String historyNextCursor;
  final bool isHistoryLoading;
  final bool isLoadingMoreHistory;
  final bool hasLoadedHistory;
  final String? historyError;

  HistoryLoaded({
    required this.createdRides,
    required this.joinedRides,
    required this.currentUserId,
    this.activeTab = MyRidesTab.created,
    this.historyRole = RideHistoryRole.created,
    this.historyStatus = RideHistoryStatusFilter.all,
    this.historyRides = const [],
    this.historyNextCursor = '',
    this.isHistoryLoading = false,
    this.isLoadingMoreHistory = false,
    this.hasLoadedHistory = false,
    this.historyError,
  });

  bool get hasMoreHistory => historyNextCursor.isNotEmpty;

  HistoryLoaded copyWith({
    List<RideData>? createdRides,
    List<RideData>? joinedRides,
    String? currentUserId,
    MyRidesTab? activeTab,
    RideHistoryRole? historyRole,
    RideHistoryStatusFilter? historyStatus,
    List<RideHistoryItem>? historyRides,
    String? historyNextCursor,
    bool? isHistoryLoading,
    bool? isLoadingMoreHistory,
    bool? hasLoadedHistory,
    String? historyError,
    bool clearHistoryError = false,
  }) {
    return HistoryLoaded(
      createdRides: createdRides ?? this.createdRides,
      joinedRides: joinedRides ?? this.joinedRides,
      currentUserId: currentUserId ?? this.currentUserId,
      activeTab: activeTab ?? this.activeTab,
      historyRole: historyRole ?? this.historyRole,
      historyStatus: historyStatus ?? this.historyStatus,
      historyRides: historyRides ?? this.historyRides,
      historyNextCursor: historyNextCursor ?? this.historyNextCursor,
      isHistoryLoading: isHistoryLoading ?? this.isHistoryLoading,
      isLoadingMoreHistory: isLoadingMoreHistory ?? this.isLoadingMoreHistory,
      hasLoadedHistory: hasLoadedHistory ?? this.hasLoadedHistory,
      historyError: clearHistoryError
          ? null
          : (historyError ?? this.historyError),
    );
  }
}

class HistoryError extends HistoryState {
  final String message;

  HistoryError(this.message);
}

class HistoryCubit extends Cubit<HistoryState> {
  final RideService _rideService;
  final UserRepository _userRepository;
  final _realtimeSubscriptions = <StreamSubscription<void>>[];

  HistoryCubit(
    this._rideService, {
    UserRepository? userRepository,
    RealtimeService? realtime,
  }) : _userRepository = userRepository ?? getIt<UserRepository>(),
       super(HistoryInitial()) {
    if (realtime != null) {
      _realtimeSubscriptions.add(
        realtime.rideRefresh.listen((_) => loadMyRides()),
      );
      _realtimeSubscriptions.add(realtime.resync.listen((_) => loadMyRides()));
    }
  }

  @override
  void emit(HistoryState state) {
    if (!isClosed) super.emit(state);
  }

  Future<void> loadMyRides({MyRidesTab? preserveTab}) async {
    final current = state;
    final activeTab =
        preserveTab ??
        (current is HistoryLoaded ? current.activeTab : MyRidesTab.created);
    final historyRole = current is HistoryLoaded
        ? current.historyRole
        : RideHistoryRole.created;
    final historyStatus = current is HistoryLoaded
        ? current.historyStatus
        : RideHistoryStatusFilter.all;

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
          activeTab: activeTab,
          historyRole: historyRole,
          historyStatus: historyStatus,
        ),
      );

      if (activeTab == MyRidesTab.history) {
        await loadHistory();
      }
    } catch (e) {
      emit(HistoryError(_friendlyError(e)));
    }
  }

  Future<void> selectTab(MyRidesTab tab) async {
    final current = state;
    if (current is! HistoryLoaded) return;
    if (current.activeTab == tab) return;

    emit(current.copyWith(activeTab: tab));
    if (tab == MyRidesTab.history &&
        !current.hasLoadedHistory &&
        !current.isHistoryLoading) {
      await loadHistory();
    }
  }

  Future<void> setHistoryRole(RideHistoryRole role) async {
    final current = state;
    if (current is! HistoryLoaded) return;
    if (current.historyRole == role && current.hasLoadedHistory) return;

    emit(
      current.copyWith(
        historyRole: role,
        historyRides: const [],
        historyNextCursor: '',
        hasLoadedHistory: false,
        clearHistoryError: true,
      ),
    );
    await loadHistory();
  }

  Future<void> setHistoryStatus(RideHistoryStatusFilter status) async {
    final current = state;
    if (current is! HistoryLoaded) return;
    if (current.historyStatus == status && current.hasLoadedHistory) return;

    emit(
      current.copyWith(
        historyStatus: status,
        historyRides: const [],
        historyNextCursor: '',
        hasLoadedHistory: false,
        clearHistoryError: true,
      ),
    );
    await loadHistory();
  }

  Future<void> loadHistory() async {
    final current = state;
    if (current is! HistoryLoaded) return;

    emit(
      current.copyWith(
        isHistoryLoading: true,
        isLoadingMoreHistory: false,
        clearHistoryError: true,
      ),
    );

    try {
      final page = await _rideService.getRideHistory(
        role: current.historyRole.apiValue,
        status: current.historyStatus.apiValue,
      );
      final latest = state;
      if (latest is! HistoryLoaded) return;
      emit(
        latest.copyWith(
          historyRides: page.rides,
          historyNextCursor: page.nextCursor,
          isHistoryLoading: false,
          hasLoadedHistory: true,
          clearHistoryError: true,
        ),
      );
    } catch (e) {
      final latest = state;
      if (latest is! HistoryLoaded) return;
      emit(
        latest.copyWith(
          isHistoryLoading: false,
          hasLoadedHistory: true,
          historyError: _friendlyError(e),
        ),
      );
    }
  }

  Future<void> loadMoreHistory() async {
    final current = state;
    if (current is! HistoryLoaded) return;
    if (!current.hasMoreHistory ||
        current.isHistoryLoading ||
        current.isLoadingMoreHistory) {
      return;
    }

    emit(current.copyWith(isLoadingMoreHistory: true, clearHistoryError: true));

    try {
      final page = await _rideService.getRideHistory(
        role: current.historyRole.apiValue,
        status: current.historyStatus.apiValue,
        cursor: current.historyNextCursor,
      );
      final latest = state;
      if (latest is! HistoryLoaded) return;
      emit(
        latest.copyWith(
          historyRides: [...latest.historyRides, ...page.rides],
          historyNextCursor: page.nextCursor,
          isLoadingMoreHistory: false,
          clearHistoryError: true,
        ),
      );
    } catch (e) {
      final latest = state;
      if (latest is! HistoryLoaded) return;
      emit(
        latest.copyWith(
          isLoadingMoreHistory: false,
          historyError: _friendlyError(e),
        ),
      );
    }
  }

  Future<void> leaveRide(int rideId) async {
    try {
      final success = await _rideService.leaveRide(rideId);
      if (success) {
        await loadMyRides();
      }
    } catch (e) {
      emit(HistoryError(_friendlyError(e)));
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('network') ||
        text.contains('offline')) {
      return 'You are offline. Reconnect to book or message.';
    }
    return 'Could not load your rides right now. Please try again.';
  }

  @override
  Future<void> close() async {
    await Future.wait(
      _realtimeSubscriptions.map((subscription) => subscription.cancel()),
    );
    return super.close();
  }
}
