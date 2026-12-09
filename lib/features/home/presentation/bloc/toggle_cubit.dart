import 'package:flutter_bloc/flutter_bloc.dart';

part 'toggle_state.dart';

class ToggleCubit extends Cubit<ToggleState> {
  ToggleCubit() : super(ToggleInitial());

  void switchToOffer() {
    if (state is! ToggleOffer) {
      emit(ToggleAnimating());
      Future.delayed(const Duration(milliseconds: 500), () {
        emit(ToggleOffer());
      });
    }
  }

  void switchToRequest() {
    if (state is! ToggleRequest) {
      if (state is ToggleOffer) {
        emit(ToggleOfferClosing());
        Future.delayed(const Duration(milliseconds: 300), () {
          emit(ToggleAnimating());
          Future.delayed(const Duration(milliseconds: 500), () {
            emit(ToggleRequest());
          });
        });
      } else {
        emit(ToggleAnimating());
        Future.delayed(const Duration(milliseconds: 500), () {
          emit(ToggleRequest());
        });
      }
    }
  }

  String get currentSelection {
    if (state is ToggleOffer) return 'Offer';
    if (state is ToggleRequest) return 'Request';
    return 'Request';
  }

  bool get isAnimating => state is ToggleAnimating;
}
