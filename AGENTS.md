# AGENTS.md — MRIDE Flutter app (standing rules)

Read this first every session. Then read `docs/workflow.md` (how to work), the open parts of `docs/ui-tasks.md` (what to do), `docs/design-spec.md` (behaviour and fallback design) and `docs/design/README.md` (how the Stitch designs are used). Read only the task table, Open questions and the latest 3 handoff notes of `docs/ui-tasks.md`.

## Project
MRIDE is a faculty-only carpool app for MRIIRS (Faridabad, India). This repo is the **Flutter app only**. Never edit the backend repo.
Goal: bring the UI/UX to a polished, Uber-like standard (map-first, clear ride lifecycle, trust cues) on top of the existing features.

## Stack
- Flutter and Material widgets with shadcn_ui. `lib/main.dart` starts `ShadApp.router` with the two variants in `lib/shared/themes/shad_theme.dart` and currently selects light mode.
- flutter_bloc for Blocs and Cubits, get_it DI in `lib/injection.dart`, and GoRouter via `lib/shared/router/app_router.dart` and feature route lists.
- Dio via `lib/core/network/dio_client.dart`, SharedPreferences for current session storage and local caches, and web_socket_channel via `lib/core/services/websocket.dart`.
- Feature modules in `lib/features/` use data/domain/presentation layers where present. Shared API services live in `lib/core/services/`.
- google_maps_flutter renders maps, geolocator reads device location, and http calls Google Maps web services. flutter_dotenv loads configuration. Firebase Core is initialized and firebase_messaging is declared for push.
Follow the existing structure and patterns. Do not introduce a new state-management or routing library.

## Backend contract (source of truth)
- `docs/backend/openapi.yaml` and `docs/backend/contract-changes.md` (copied from the backend repo; the user refreshes them).
- Never invent endpoints, fields, or error codes. If something is missing, record it under "Open questions" in `docs/ui-tasks.md` and build against the documented shape.
- Auth/session rules (from the backend contract):
  - Send `X-Refresh-Rotation: 1` on `/auth/signup`, `/auth/signin`, `/auth/refresh`. After every refresh, replace BOTH saved tokens together, and serialize refresh calls (only one in flight; others wait for its result).
  - Access token goes in `Authorization: Bearer`; the refresh token only in the `/auth/refresh` body.
  - On HTTP 401 with code `token_expired`: refresh once, retry the original request once. On `token_invalid` (or a failed refresh): clear the session and go to sign-in.
  - `/ws`: the server closes with code 4401 when the access token expires. Refresh, then reconnect with the new token. Prefer the Authorization header or subprotocol over the `token` query parameter.
  - `GET /me` restores the session at app start. `POST /auth/logout` and `/auth/logout-all` end sessions.
  - Handle `413 body_too_large`, `429 rate_limited` (honour `Retry-After`), `403 email_domain_not_allowed`, `403 driver_not_verified`, `403 avatar_required`.
- `avatar_url` is nullable: null means show an initials avatar.
- Times from the API are ISO-8601 UTC. Convert to local for display with the formatter in `lib/core/utils` (F01). Never display weeks ("57w ago").

## Design source of truth (Google Stitch export)
- The approved visuals are in `docs/design/`, exported from Google Stitch: `screens/<name>/screen.html` + `screen.png`, `screen-map.md` (Stitch screen -> app screen, route, task), `token-map.md`, and `gaps.md`. There is no `DESIGN.md`: the design tokens live in the `tailwind-config` script block of any `screen.html` (identical in all). `gaps.md` and `screen-map.md` are pre-seeded by the operator: read them before building any screen, and treat every HIDE/FIX/DECIDE item as binding.
- **Visual parity** with the Stitch screens is the goal for layout, spacing, colours, typography, icons and component shapes. **Behaviour, data, states, navigation rules and security** come from `docs/design-spec.md` and the backend contract. If they conflict: visuals follow Stitch; data, flows and security follow the contract and design-spec. Record every conflict in `docs/design/gaps.md`.
- **Translate, never embed.** No WebView and no pasted HTML. Rebuild each screen with Flutter/shadcn_ui widgets and the shared components from F01. Convert the tokens in `DESIGN.md` into the theme (`shad_theme.dart`) once; widgets read theme tokens only. Tailwind values map as: 1 spacing unit = 4 logical px; map `rounded-*`, shadows and font sizes to theme tokens.
- **Stitch content is placeholder.** Names, prices, photos, avatars and the map picture are mock data. Never ship them: bind to API data, use `AppAvatar` (initials fallback), use Google Maps for maps.
- **Elements with no backend support** (for example ratings, wallet, eco statistics): do not fake data. Hide them, or build them only behind a disabled flag, and list them in `docs/design/gaps.md` for the user to decide.
- **Screens with no Stitch reference:** follow `docs/design-spec.md` using the same tokens and components, and note it in `screen-map.md`.
- **Icons:** Stitch uses Material Symbols Rounded. Use Flutter's built-in `Icons.*_rounded` (closest match, no new package). Do not add an icon package without asking.
- **Fonts:** Plus Jakarta Sans (display, headline, title), Instrument Sans (body, label, caption), Source Code Pro (licence plates), bundled as app assets (open-source Google Fonts).
- **Dark mode:** use dark tokens from `DESIGN.md` if it defines them; otherwise derive them from the light tokens and flag it as an assumption in `gaps.md`.

## Fixed facts
- Login is institute email + password, with email OTP. The institute domain is `mriu.edu.in`. There is no Google login.
- Profile photo: optional upload step right after sign-up OTP verification, and from the profile page. Google photo import is on hold; leave the existing `google_sign_in` setup untouched and do not build on it.
- Firebase project `mridefront` is for push notifications only. iOS bundle `com.mriirs.mride`, Android package `com.saby.mride`.
- Live trip tracking is out of scope. Do not fake live movement. Show real rides only.
- **Subscriptions stay as a feature**: a subscription is a repeating ride (a recurring event) with its own dedicated chat room, already implemented in the backend and in the existing `features/subscriptions` code. Reuse and restyle that code; do not merge subscriptions into ordinary rides.
- **Route lines on maps are required.** The Routes/Directions API and billing are already enabled. Compute a route once per distinct origin/destination pair, cache it, never call it on map pan or per frame, and fall back to a straight line on failure.
- **Price is "price per seat", set by the driver only.** There is no "fair split" badge or suggestion. Passengers see the price and cannot change it.
- **No vehicle colour.** Vehicles are identified by make/model (name) and plate only.
- **Safe defaults until the operator decides otherwise:** hide driver ratings and department everywhere; no "Contact campus transport desk" button; offline copy must not promise cached rides.

## UI rules
- Light and dark themes from design tokens; no hard-coded colours, sizes, or fonts in widgets.
- Every screen handles: loading (skeleton), empty (with a next action), error (with retry), offline.
- Touch targets >= 48dp. Provide semantics labels for icon buttons and status chips. Do not rely on colour alone for status.
- Keep widgets small; put logic in Cubits, not widgets. No business logic in `build`.
- No fake or placeholder data in production code paths.

## Commands
- Analyze: `flutter analyze`
- Test: `flutter test`
- Format: `dart format .`
Do NOT run release builds, `flutter build ipa/apk`, or anything that creates large artifacts: the user's disk is nearly full. The user runs the app on the simulator and reports back. Always run analyze + tests before saying a task is done.

## Hard safety rules (override any task wording)
- Never run destructive commands: `rm -rf` outside build/cache dirs, `git reset --hard`, `git clean -fd`, `git push --force`.
- Do not read, print, copy, or commit `.env`, keystores (`*.jks`, `upload-keystore*`), `GoogleService-Info.plist`, `google-services.json` contents, or API keys. Never paste secrets into notes or tests.
- Do not change bundle IDs, package names, signing config, Firebase options, or `Info.plist` URL schemes unless a task says so.
- Before starting a task create a git tag `pre-<id>`; commit only that task's changes with message `<id>: <summary>`.
- Keep existing behaviour working unless the task says to change it. If a change breaks an existing flow, say so.

## Working rules
- One task per session unless told otherwise. Do not start the next task.
- Prefer targeted search over reading the whole repo. Do not refactor unrelated code.
- If blocked (missing endpoint, unclear design), write the blocker in `docs/ui-tasks.md` and stop.