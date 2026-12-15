import 'package:get_it/get_it.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/core/services/google_auth_service.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/location_cache.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/home/data/datasources/user_local_datasource.dart';
import 'package:mride/features/home/data/repositories/user_repository.dart';
import 'package:mride/features/home/domain/repositories/user_repository.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/features/location_search/data/places_repository.dart';
import 'package:mride/features/location_search/presentation/bloc/location_search_cubit.dart';

import 'package:mride/features/history/presentation/bloc/history_cubit.dart';
import 'package:mride/features/history/presentation/bloc/history_toggle_cubit.dart';

import 'package:mride/core/services/realtime_service.dart';
import 'package:mride/core/services/websocket.dart';
import 'package:mride/features/notifications/data/datasources/notification_local_datasource.dart';
import 'package:mride/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:mride/features/notifications/domain/repositories/notification_repository.dart';
import 'package:mride/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:mride/shared/navigation/notification_badge_cubit.dart';
import 'package:mride/shared/themes/theme_cubit.dart';

import 'package:mride/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:mride/features/settings/domain/repositories/settings_repository.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';

import 'package:mride/features/subscriptions/presentation/bloc/subscription_cubit.dart';
import 'package:mride/features/subscriptions/presentation/bloc/subscription_toggle_cubit.dart';

import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';

import 'core/services/chat_service.dart';

final GetIt getIt = GetIt.instance;

Future<void> setupDependencies() async {
  final themeCubit = ThemeCubit();
  await themeCubit.load();
  getIt.registerSingleton<ThemeCubit>(themeCubit);

  final dioClient = DioClient();
  await dioClient.init();
  getIt.registerSingleton<DioClient>(dioClient);

  getIt.registerLazySingleton<LocationCacheService>(
    () => LocationCacheService(),
  );

  getIt.registerLazySingleton<GoogleMapsLocationService>(
    () => GoogleMapsLocationService(),
  );

  getIt.registerLazySingleton<RoutePolylineCache>(
    () => RoutePolylineCache(
      fetcher: getIt<GoogleMapsLocationService>().getRoutePoints,
    ),
  );

  getIt.registerLazySingleton<RideService>(() => RideService());

  getIt.registerLazySingleton<SubscriptionService>(() => SubscriptionService());

  getIt.registerLazySingleton<ChatService>(() => ChatService());

  getIt.registerLazySingleton<GoogleAuthService>(() => GoogleAuthService());

  getIt.registerLazySingleton<UserLocalDataSource>(() => UserLocalDataSource());

  getIt.registerLazySingleton<UserRepository>(
    () => UserRepositoryImpl(getIt<DioClient>(), getIt<UserLocalDataSource>()),
  );

  getIt.registerLazySingleton<WebSocketService>(() => WebSocketService());
  getIt.registerLazySingleton<RealtimeService>(
    () => RealtimeService(getIt<WebSocketService>()),
    dispose: (service) => service.close(),
  );

  getIt.registerLazySingleton<NotificationLocalDataSource>(
    () => NotificationLocalDataSource(),
  );

  getIt.registerLazySingleton<NotificationRepository>(
    () => NotificationRepositoryImpl(
      getIt<DioClient>(),
      getIt<NotificationLocalDataSource>(),
    ),
  );

  getIt.registerLazySingleton<SettingsRepository>(
    () => SettingsRepositoryImpl(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<PlacesRepository>(
    () => PlacesRepositoryImpl(getIt<DioClient>()),
  );

  getIt.registerFactory<HomeCubit>(
    () => HomeCubit(
      getIt<UserRepository>(),
      getIt<RideService>(),
      getIt<NotificationRepository>(),
      realtime: getIt<RealtimeService>(),
      locationService: getIt<GoogleMapsLocationService>(),
      routeCache: getIt<RoutePolylineCache>(),
    ),
  );

  getIt.registerFactory<ToggleCubit>(() => ToggleCubit());

  getIt.registerFactory<LocationSearchCubit>(
    () => LocationSearchCubit(
      getIt<PlacesRepository>(),
      locationService: getIt<GoogleMapsLocationService>(),
    ),
  );

  getIt.registerFactory<HistoryCubit>(
    () =>
        HistoryCubit(getIt<RideService>(), realtime: getIt<RealtimeService>()),
  );

  getIt.registerFactory<HistoryToggleCubit>(() => HistoryToggleCubit());

  getIt.registerFactory<NotificationsCubit>(
    () => NotificationsCubit(
      getIt<NotificationRepository>(),
      realtime: getIt<RealtimeService>(),
    ),
  );

  getIt.registerLazySingleton<NotificationBadgeCubit>(
    () => NotificationBadgeCubit(
      getIt<NotificationRepository>(),
      realtime: getIt<RealtimeService>(),
    ),
  );

  getIt.registerFactory<SettingsCubit>(
    () => SettingsCubit(getIt<SettingsRepository>()),
  );

  getIt.registerFactory<SubscriptionCubit>(
    () => SubscriptionCubit(getIt<SubscriptionService>()),
  );

  getIt.registerFactory<SubscriptionToggleCubit>(
    () => SubscriptionToggleCubit(),
  );

  getIt.registerFactory<ChatCubit>(
    () => ChatCubit(
      getIt<ChatService>(),
      getIt<RealtimeService>(),
      getIt<SubscriptionService>(),
    ),
  );
}
