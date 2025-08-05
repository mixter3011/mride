import 'package:equatable/equatable.dart';

import '../repositories/auth_repository.dart';

class UpdateLocationParams extends Equatable {
  final double latitude;
  final double longitude;

  const UpdateLocationParams({required this.latitude, required this.longitude});

  @override
  List<Object> get props => [latitude, longitude];
}

class UpdateLocationUseCase {
  final AuthRepository repository;

  UpdateLocationUseCase(this.repository);

  Future<void> call(UpdateLocationParams params) async {
    await repository.updateLocation(params.latitude, params.longitude);
  }
}
