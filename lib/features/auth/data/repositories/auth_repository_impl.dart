import '../../../../core/network/dio_client.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/auth_request_models.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  AuthRepositoryImpl(this.remoteDataSource);

  @override
  Future<User> signIn({
    required String email,
    required String password,
    required String phone,
  }) async {
    final model = SignInRequestModel(
      email: email,
      password: password,
      phone: phone,
    );

    final response = await remoteDataSource.signIn(model);

    final dioClient = DioClient();
    await dioClient.saveToken(response.token);
    await dioClient.saveRefreshToken(response.refreshToken);

    return response.user.toEntity();
  }

  @override
  Future<User> signUp({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    required String phone,
  }) async {
    final model = SignUpRequestModel(
      fullName: fullName,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
      phone: phone,
    );

    final response = await remoteDataSource.signUp(model);

    final dioClient = DioClient();
    await dioClient.saveToken(response.token);
    await dioClient.saveRefreshToken(response.refreshToken);

    return response.user.toEntity();
  }

  @override
  Future<void> updateLocation(double latitude, double longitude) async {
    await remoteDataSource.updateLocation(latitude, longitude);
  }

  Future<void> sendFcmToken({
    required String fcmToken,
    required String deviceId,
    required String platform,
  }) async {
    await remoteDataSource.sendFcmToken(
      fcmToken: fcmToken,
      deviceId: deviceId,
      platform: platform,
    );
  }

  Future<void> fetchNearbyRides({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) async {
    await remoteDataSource.fetchNearbyRides(
      fromLat: fromLat,
      fromLng: fromLng,
      toLat: toLat,
      toLng: toLng,
    );
  }
}
