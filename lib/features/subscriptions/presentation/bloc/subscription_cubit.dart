import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/subscription.dart';
import 'subscription_state.dart';

class SubscriptionCubit extends Cubit<SubscriptionState> {
  final SubscriptionService _subscriptionService;
  int? _currentUserId;
  String? _currentUserName;

  int? get currentUserId => _currentUserId;
  String? get currentUserName => _currentUserName;

  SubscriptionCubit(this._subscriptionService) : super(SubscriptionInitial());

  void setCurrentUserId(int userId) {
    _currentUserId = userId;
    debugPrint(
      'SubscriptionCubit: Set current user ID to $userId (type: ${userId.runtimeType})',
    );
  }

  void setCurrentUserName(String name) {
    _currentUserName = name;
    debugPrint('SubscriptionCubit: Set current user name to $name');
  }

  Future<void> loadAllSubscriptions() async {
    emit(SubscriptionLoading());
    try {
      final mySubscriptions = await _subscriptionService.getMySubscriptions();
      final subscribedRides = await _subscriptionService.getMySubscribedRides();
      final allSubscriptions = await _subscriptionService.getAllSubscriptions();

      emit(
        SubscriptionLoaded(
          mySubscriptions: mySubscriptions,
          subscribedRides: subscribedRides,
          allSubscriptions: allSubscriptions,
        ),
      );
    } catch (e) {
      emit(SubscriptionError(e.toString()));
    }
  }

  Future<void> createSubscription({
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
    try {
      await _subscriptionService.createSubscription(
        title: title,
        description: description,
        carNumber: carNumber,
        carModel: carModel,
        passengerCount: passengerCount,
        price: price,
        fromLocation: fromLocation,
        toLocation: toLocation,
        departureTime: departureTime,
        recurringDays: recurringDays,
        startDate: startDate,
        endDate: endDate,
        maxSubscribers: maxSubscribers,
        notificationTime: notificationTime,
      );

      await loadAllSubscriptions();
      emit(SubscriptionActionSuccess('Subscription created successfully'));
    } catch (e) {
      emit(SubscriptionError('Failed to create subscription: ${e.toString()}'));
      await loadAllSubscriptions();
    }
  }

  Future<void> subscribeToRide(int subscriptionId) async {
    try {
      await _subscriptionService.subscribeToRide(subscriptionId);
      await loadAllSubscriptions();
      emit(SubscriptionActionSuccess('Subscribed successfully'));
    } catch (e) {
      emit(SubscriptionError('Failed to subscribe: ${e.toString()}'));
      await loadAllSubscriptions();
    }
  }

  Future<void> unsubscribeFromRide(int subscriptionId) async {
    try {
      await _subscriptionService.unsubscribeFromRide(subscriptionId);
      await loadAllSubscriptions();
      emit(SubscriptionActionSuccess('Unsubscribed successfully'));
    } catch (e) {
      emit(SubscriptionError('Failed to unsubscribe: ${e.toString()}'));
      await loadAllSubscriptions();
    }
  }

  Future<void> deleteSubscription(int subscriptionId) async {
    try {
      await _subscriptionService.deleteSubscription(subscriptionId);
      await loadAllSubscriptions();
      emit(SubscriptionActionSuccess('Subscription deleted successfully'));
    } catch (e) {
      emit(SubscriptionError('Failed to delete subscription: ${e.toString()}'));
      await loadAllSubscriptions();
    }
  }

  Future<void> toggleNotifications(int subscriptionId, bool enabled) async {
    try {
      await _subscriptionService.toggleNotifications(subscriptionId, enabled);
      await loadAllSubscriptions();
      emit(
        SubscriptionActionSuccess(
          enabled ? 'Notifications enabled' : 'Notifications disabled',
        ),
      );
    } catch (e) {
      emit(SubscriptionError(e.toString()));
      await loadAllSubscriptions();
    }
  }

  Future<void> searchSubscriptions({
    String? from,
    String? to,
    String? departureTime,
    String? weekDay,
  }) async {
    emit(SubscriptionLoading());
    try {
      final results = await _subscriptionService.searchSubscriptions(
        from: from,
        to: to,
        departureTime: departureTime,
        weekDay: weekDay,
      );

      if (state is SubscriptionLoaded) {
        emit((state as SubscriptionLoaded).copyWith(allSubscriptions: results));
      } else {
        final mySubscriptions = await _subscriptionService.getMySubscriptions();
        final subscribedRides = await _subscriptionService
            .getMySubscribedRides();

        emit(
          SubscriptionLoaded(
            mySubscriptions: mySubscriptions,
            subscribedRides: subscribedRides,
            allSubscriptions: results,
          ),
        );
      }
    } catch (e) {
      emit(SubscriptionError(e.toString()));
    }
  }
}
