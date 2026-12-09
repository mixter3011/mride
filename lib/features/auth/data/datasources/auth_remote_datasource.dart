import '../../../../core/network/dio_client.dart';
import '../models/auth_request_models.dart';
import '../models/auth_response_models.dart';

abstract class AuthRemoteDataSource {
  Future<AuthResponseModel> signIn(SignInRequestModel model);
  Future<AuthResponseModel> signUp(SignUpRequestModel model);
  Future<void> updateLocation(double latitude, double longitude);

  Future<void> sendFcmToken({
    required String fcmToken,
    required String deviceId,
    required String platform,
  });

  Future<void> fetchNearbyRides({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  });
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final DioClient dio;

  AuthRemoteDataSourceImpl(this.dio);

  @override
  Future<AuthResponseModel> signIn(SignInRequestModel model) async {
    final response = await dio.post('/auth/signin', data: model.toJson());
    return AuthResponseModel.fromJson(response.data);
  }

  Future<AuthResponseModel> signUp(SignUpRequestModel model) async {
    final response = await dio.post('/auth/signup', data: model.toJson());
    return AuthResponseModel.fromJson(response.data);
  }

  @override
  Future<void> updateLocation(double latitude, double longitude) async {
    await dio.put(
      '/update/location',
      data: {'latitude': latitude, 'longitude': longitude},
    );
  }

  @override
  Future<void> sendFcmToken({
    required String fcmToken,
    required String deviceId,
    required String platform,
  }) async {
    await dio.post(
      '/fcm/token',
      data: {
        'fcm_token': fcmToken,
        'device_id': deviceId,
        'platform': platform,
      },
    );
  }

  @override
  Future<void> fetchNearbyRides({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) async {
    await dio.get(
      '/rides/nearby',
      queryParameters: {
        'from_lat': fromLat,
        'from_lng': fromLng,
        'to_lat': toLat,
        'to_lng': toLng,
      },
    );
  }
}
