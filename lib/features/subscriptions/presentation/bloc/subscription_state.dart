import 'package:mride/core/services/subscription.dart';

abstract class SubscriptionState {}

class SubscriptionInitial extends SubscriptionState {}

class SubscriptionLoading extends SubscriptionState {}

class SubscriptionLoaded extends SubscriptionState {
  final List<SubscriptionResp> mySubscriptions;
  final List<SubscriptionResp> subscribedRides;
  final List<SubscriptionResp> allSubscriptions;

  SubscriptionLoaded({
    required this.mySubscriptions,
    required this.subscribedRides,
    required this.allSubscriptions,
  });

  SubscriptionLoaded copyWith({
    List<SubscriptionResp>? mySubscriptions,
    List<SubscriptionResp>? subscribedRides,
    List<SubscriptionResp>? allSubscriptions,
  }) {
    return SubscriptionLoaded(
      mySubscriptions: mySubscriptions ?? this.mySubscriptions,
      subscribedRides: subscribedRides ?? this.subscribedRides,
      allSubscriptions: allSubscriptions ?? this.allSubscriptions,
    );
  }
}

class SubscriptionError extends SubscriptionState {
  final String message;

  SubscriptionError(this.message);
}

class SubscriptionActionSuccess extends SubscriptionState {
  final String message;

  SubscriptionActionSuccess(this.message);
}
