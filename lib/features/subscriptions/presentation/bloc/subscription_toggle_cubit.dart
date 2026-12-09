import 'package:flutter_bloc/flutter_bloc.dart';

abstract class SubscriptionToggleState {}

class SubscriptionToggleCreated extends SubscriptionToggleState {}

class SubscriptionToggleSubscribed extends SubscriptionToggleState {}

class SubscriptionToggleAll extends SubscriptionToggleState {}

class SubscriptionToggleCubit extends Cubit<SubscriptionToggleState> {
  SubscriptionToggleCubit() : super(SubscriptionToggleAll());

  void switchToCreated() => emit(SubscriptionToggleCreated());

  void switchToSubscribed() => emit(SubscriptionToggleSubscribed());

  void switchToAll() => emit(SubscriptionToggleAll());
}
