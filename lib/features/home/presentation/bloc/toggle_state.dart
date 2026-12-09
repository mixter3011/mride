part of 'toggle_cubit.dart';

abstract class ToggleState {}

class ToggleInitial extends ToggleState {}

class ToggleRequest extends ToggleState {}

class ToggleOffer extends ToggleState {}

class ToggleOfferClosing extends ToggleState {}

class ToggleAnimating extends ToggleState {}
