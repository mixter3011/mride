import 'package:flutter_bloc/flutter_bloc.dart';

abstract class HistoryToggleState {}

class HistoryToggleCreated extends HistoryToggleState {}

class HistoryToggleJoined extends HistoryToggleState {}

class HistoryToggleAnimating extends HistoryToggleState {}

class HistoryToggleCubit extends Cubit<HistoryToggleState> {
  HistoryToggleCubit() : super(HistoryToggleCreated());

  Future<void> switchToCreated() async {
    if (state is! HistoryToggleCreated) {
      emit(HistoryToggleAnimating());
      await Future.delayed(const Duration(milliseconds: 300));
      emit(HistoryToggleCreated());
    }
  }

  Future<void> switchToJoined() async {
    if (state is! HistoryToggleJoined) {
      emit(HistoryToggleAnimating());
      await Future.delayed(const Duration(milliseconds: 300));
      emit(HistoryToggleJoined());
    }
  }
}
