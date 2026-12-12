import 'package:flutter_bloc/flutter_bloc.dart';

part 'toggle_state.dart';

class ToggleCubit extends Cubit<ToggleState> {
  ToggleCubit() : super(const ToggleRequest());

  void switchToOffer() => emit(const ToggleOffer());

  void switchToRequest() => emit(const ToggleRequest());
}
