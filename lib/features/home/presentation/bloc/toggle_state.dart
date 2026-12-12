part of 'toggle_cubit.dart';

sealed class ToggleState {
  const ToggleState();
}

class ToggleRequest extends ToggleState {
  const ToggleRequest();
}

class ToggleOffer extends ToggleState {
  const ToggleOffer();
}
