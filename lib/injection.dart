import 'package:get_it/get_it.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/features/home/data/datasources/user_local_datasource.dart';
import 'package:mride/features/home/data/repositories/user_repository.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';

final GetIt getIt = GetIt.instance;

Future<void> setupDependencies() async {
  final dioClient = DioClient();
  await dioClient.init();
  getIt.registerSingleton<DioClient>(dioClient);

  getIt.registerLazySingleton<UserLocalDataSource>(() => UserLocalDataSource());

  getIt.registerLazySingleton<UserRepository>(
    () => UserRepositoryImpl(getIt<DioClient>(), getIt<UserLocalDataSource>()),
  );
}
