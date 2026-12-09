# MRIDE Flutter frontend

- `lib/main.dart` loads configuration with flutter_dotenv, initializes Firebase Core and DI, and mounts `ShadApp.router` with root Auth and Splash Blocs.
- `lib/injection.dart` registers services, repositories and feature Cubits in get_it. Route builders provide feature state with BlocProvider.
- `lib/shared/router/app_router.dart` composes the feature route lists with GoRouter. `/` is the startup screen, while `/home` uses a drawer for feature navigation.
- Features live in `lib/features/`. Auth, Home, Settings and Notifications have data/domain/presentation layers. Rides, History, Chat and Subscriptions also use shared services directly.
- `lib/core/network/dio_client.dart` handles HTTP and token refresh. Tokens are currently stored in SharedPreferences and Splash checks local session state. F02 covers contract-based restoration and session hardening.
- `lib/core/services/websocket.dart` uses web_socket_channel for realtime events. Firebase is reserved for push. The app initializes Firebase Core and declares firebase_messaging. The dormant Google Sign-In setup is initialized separately.
- `google_maps_flutter` renders maps. Geolocator supplies GPS, while `GoogleMapsLocationService` uses http for Places, Distance Matrix and Directions. Location and map cache services use SharedPreferences.
- `lib/shared/themes/shad_theme.dart` configures the active Shad themes. Both variants are wired, with light mode selected in `main.dart`. Shad component styling and Material widgets share that app entry point.
- `lib/core/services/ride.dart`, `subscription.dart` and `chat_service.dart` keep one-off rides, recurring rides and chat API calls distinct.
- `lib/core/utils/` currently contains ride filtering. The shared time formatter, Stitch themes and shared components are tracked under F01.
- `docs/backend/openapi.yaml` defines the documented API. `docs/design-spec.md` defines behaviour and the Stitch inventory in `docs/design/` maps the visual references.
