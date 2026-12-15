# docs/ui-tasks.md — MRIDE Flutter task list (living document)

Status: `[ ]` todo · `[~]` partial · `[x]` done · `[!]` blocked · `[-]` on hold
The user adds tasks at the bottom of the table. The agent updates statuses and the sections below. Each UI task builds the screen to match its Stitch reference in `docs/design/` (see `docs/design/screen-map.md`).

## Tasks

| ID | Task | Status | Needs backend | Acceptance criteria |
|----|------|--------|---------------|---------------------|
| F00 | Recon + verification: write `docs/frontend-architecture.md` (<= 20 lines); correct the Stack section of AGENTS.md; VERIFY and extend the pre-seeded `docs/design/gaps.md` and `docs/design/screen-map.md` against `docs/backend/openapi.yaml` (fill endpoints and routes, confirm the section C contract checks, add anything missed); write `docs/design/token-map.md` from the `tailwind-config` block (colour roles light + dark, radii, spacing, type scale, motion -> `shad_theme.dart`); record the analyze/test baseline | [x] | - | Files exist and are accurate; no app code changed; every DECIDE item is listed for the operator; unknowns listed |
| F01 | Design foundation from Stitch (see F01 documentation handoff below): implement tokens (light + dark) from `token-map.md`, bundle Plus Jakarta Sans / Instrument Sans / Source Code Pro, shared components matching Stitch (`AppAvatar` with initials fallback, `StatusChip`, `EmptyState`, `ErrorState`, `SkeletonBox`, buttons, inputs with leading icon, ride card, notification tile, segmented control, bottom nav), and the time formatter in `lib/core/utils` | [x] | - | Theme values match the tailwind tokens; components render in both themes; formatter tests ("12m", "5h", "Yesterday", "Oct 28", "Oct 28, 2025", never weeks) |
| F02 | Session layer: DioClient interceptor with rotation header, serialized refresh, `token_expired` retry-once, `token_invalid` sign-out, secure token storage, session restore via `GET /me`, WebSocket reconnect on close 4401 | [x] | T04 (done) | Mocked-Dio tests: concurrent 401s trigger one refresh; no replay loop; app start restores a valid session; the handoff states whether the login-persistence failure was frontend, backend or both |
| F02a | Rotation header, serialized refresh, at most one replay, invalid-token sign-out | [x] | T04 | Mocked-Dio concurrency, replay and failure tests |
| F02b | Secure token storage and startup restore via GET /me | [x] | T04 | Migration and startup tests, full Flutter suite |
| F02c | WebSocket reconnect on 4401 | [x] | T04 | Refresh once and reconnect with rotated access token |
| F03 | App shell: navigation pattern per Stitch (default bottom nav: Home, Rides, Chats, Profile), notification bell with unread badge, route structure, deep-link target stub | [x] | - | Matches the Stitch shell in both themes; old drawer removed; route tests |
| F03a | App shell, bottom nav, notification badge cubit/bell, ShellRoute wiring, deep-link resolver & ride stub | [x] | - | Shell renders in light/dark; tabs switch cleanly; unread badge reads `/notifications/unread-count`; deep-link tests pass |
| F03b | Remove the legacy feature drawers and keep every existing destination reachable from the shell | [x] | - | Notification bell, Recurring rides and existing routes reachable. The shared Home menu was added in FUI-recovery |
| F04 | Auth screens per Stitch: landing, sign in (email + password only, no phone OTP), sign up (domain hint from config, password rules matching the backend policy, Terms/Privacy consent), OTP screen (6 boxes, resend countdown from Retry-After, wrong/expired/locked states), forgot/reset as a linear two-step flow that includes the code field, error mapping | [x] | T06a (done); T06c-T06e for the final OTP flow | Widget tests for validation, OTP states and error mapping; matches Stitch; no overlap of art and fields |
| F04a | Stitch faculty landing and email-only sign in | [x] | T06a | Only email and password are sent. Faculty email validation and recovery entry work |
| F04b | Stitch signup with consent and documented fields | [x] | T06a | Mobile required, policy links configurable, 8-character minimum |
| F04c | Stitch OTP and linear recovery | [x] | T06c–T06e | Code entry, resend wait, generic error and password reset |
| F04d | Fix physical-device findings | [~] | - | Landing, shared inputs, email handling, API errors and device checklist |
| F04d-1 | Trace landing buttons and verify auth routes | [~] | - | Both taps navigate in production-router tests. Device trace pending |
| F04d-2 | Apply Stitch shared text input styling | [x] | - | Field size, focus and larger text |
| F04d-3 | Leave email domain enforcement to the server | [x] | T06 | Outside-domain email reaches the API |
| F04d-4 | Normalize auth errors and optional phone payload | [x] | T23 | Both error shapes are safe and phone is omitted when absent |
| F04d-5 | Document physical iPhone verification | [x] | - | Exact operator steps and diagnostic expectations |
| FUI-recovery | Restore the redesigned app and fix Home, navigation and logout | [~] | - | Offer opens its sheet, menu entries reach their destinations, and logout lives in Account settings. Physical build retest pending |
| F05 | Avatar: optional photo step after OTP, change/remove on Profile, `AppAvatar` used app-wide | [ ] | T07b-T07d | Crop/compress under 2 MB; presigned upload per contract; null avatar shows initials |
| F06 | Home map + rides per Stitch: Offer/Request control, single location card, nearby cards, map car markers (rotated by `heading_deg`, idle pulse, time chip), card<->marker sync, own rides pinned with role chip, route line for the selected ride (cached, never on pan) | [x] | T02, T09 (done) | Joined ride shows in the nearby list; <= ~20 animated markers; route is requested once per origin/destination pair and cached; empty state has an action; cubit mapping tests |
| F06a | Home layout per Stitch: Request/Offer control, single location card, draggable nearby sheet with ride cards & empty state | [x] | T02, T09 | Layout matches Stitch in light/dark; own rides pinned with role chip; empty state has "Offer a ride"; tests pass |
| F06b | Map car markers rotated by `heading_deg`, idle pulse, time chip, card-marker sync, own rides pinned; cap animated markers at ~20 | [x] | T02, T09 | Rotated markers with pulse and time chip; tap marker selects card & card tap pans map; capped at 20 animated markers |
| F06c | Cached route line for the selected ride (one Directions request per origin/destination pair, never on pan, straight-line fallback) | [x] | T02, T09 | Route requested once per distinct pair and cached in memory; straight-line fallback on error; never called on pan |
| F06d | Fix discovery of rides offered by other users | [~] | T02 | A passenger can refresh Home and see matching one-off offers for today and later in the week. Two-account device retest pending |
| F07 | Full-screen location search per Stitch: saved, recent, campus, choose-on-map, "Use current location", Places Autocomplete (New) with debounce, session tokens, stale-request cancel, local-first results, Google attribution when predictions are shown, loading/empty/error/offline states | [x] | T10a (done); T10b, T10c | Keyboard never covers results; fast first paint; tests for debounce, cancel and out-of-order responses |
| F07a | Full-screen search UI with saved, recent, single campus point, Choose on map, and "Use current location" | [x] | T10a | Two pinned fields + single scroller; loads `/places/saved`, `/places/recent`, `/places/campus` (404-safe); GPS permission notice; tests pass |
| F07b | Places Autocomplete (New) with 200ms debounce, session tokens, stale-request cancel, local-first results, details-on-select, and Google attribution | [x] | T10a | Debounce, cancel, out-of-order, session-token, local-first, and "Powered by Google" attribution tests pass |
| F08 | Create ride flow per Stitch: route preview (line, distance, duration), date/time, Repeat (days; creates a subscription via the existing flow), seats, price per seat entered by the driver (no fair-split badge), vehicle make/model + plate (no colour); handle `403 driver_not_verified` and `403 avatar_required` | [x] | T10d, T13b | Validation, review step, success state, clear error cards; Repeat on creates a subscription with its chat room |
| F09 | Ride detail per Stitch with all variants: not joined (Join + confirm), joined (Leave + confirm dialog), driver view (manage/cancel), full, completed, cancelled; route line, driver/passengers with avatars, masked plate from the API, "Verified driver" only when `verified` is true | [x] | T13a (done), T13c | Inaccessible rides show a not-found state; no raw plate computed on the client; route cached |
| F10 | Rides tab per Stitch: Created / Joined / History with cursor pagination and status filter | [x] | T03, T05 (done) | History pages load; empty states have actions |
| F11 | Chats per Stitch: list with ride context and unread badges; group thread (header with route, time and participant avatars; sender names on incoming bubbles; quick replies including "At pickup point"; sending/failed/retry; read-only banner for expired chats) | [x] | T14d | Rows show route, date, role, status, counterpart avatar; expired chats read-only |
| F12 | Notifications per Stitch: grouped Today/Earlier, typed icons, grouped chat messages, deep-link on tap, mark all read | [x] | T14b, T14c | Never shows "57w ago"; tap opens the right screen |
| F13 | Profile and Account settings per Stitch (tabs Vehicle | Edit profile | Notifications): single Edit mode, saved places as addresses, vehicle form, notification toggles from the API, theme switch, logout and logout-all; hide Colour/Department until supported | [x] | T10d | No raw coordinates anywhere; changing the plate warns that re-verification is needed |
| F13a | ThemeCubit (light/dark persistence), SavedPlace model, SettingsRepository/Cubit saved places + logout/logout-all | [x] | T10d | Theme persists; saved places load; logout & logout-all revoke sessions and clear tokens |
| F13b | Stitch Profile tab (`/profile`) and Account settings (`/settings`) hiding unsupported controls per Operator answers | [x] | T10d | No raw coordinates; unsupported controls hidden; theme toggle, edit profile, phone, password, logout & logout-all work in light/dark |
| F14 | Driver verification flow per Stitch: stepper, per-document entry form (number, DOB for licence, holder name), capture/gallery, upload progress, status mapping (processing -> Submitted, needs_review -> Under review, approved, rejected with reason, expired); no raw numbers displayed; no review-time promises | [!] | T11b-T12e | Blocked until the backend tasks ship |
| F15 | Polish: offline and permission-denied states, dark-mode QA, accessibility pass, empty-state copy, re-check every screen against Stitch | [ ] | - | Per-screen checklist in the handoff; deviations logged in gaps.md |
| F16 | Subscriptions per design-spec (no Stitch yet): Profile -> Recurring rides list (offered / joined), detail (route, days, time, price per seat, subscribers), join/leave with confirm, dedicated subscription chat (thread pattern + "Repeats" chip, also listed in Chats); reuse and restyle the existing `features/subscriptions` code | [ ] | existing subscription endpoints | Existing behaviour preserved; screens use shared components and tokens; chat room opens from the subscription and from Chats |
| F24 | Realtime layer: one `RealtimeService` wrapping the existing `WebSocketService` with typed streams (`rideChanged`, `notification`, `chatMessage`, `unreadCounts`); connect when the session is ready, reconnect with backoff, on app resume and after token refresh (close 4401); dedupe by id. Home/Rides/Notifications/Chat cubits subscribe: `ride_changed` triggers a debounced (500 ms) refetch of nearby and my rides; `notification` updates the bell badge instantly; `chat_message` appends to the open thread and updates list previews and unread badges. Fallback while Home is visible: refetch every 30 s and on resume and on pull-to-refresh | [x] | T31 | Fake-stream tests for each event; badge changes without navigation; a ride created on another device appears on Home without refresh once T31 is deployed; no duplicate rows on reconnect |
| F25 | Chat that feels native (WhatsApp / Messages): reversed list anchored to the bottom; optimistic send (message appears instantly with a local id, state sending -> sent -> delivered/read per what the backend provides, failed with tap-to-retry); scroll to bottom on send and on incoming messages unless the user is reading older ones (then a "new messages" chip); sender grouping with bubble tails, date separators, long-press copy, light haptic on send, multi-line composer growing to 5 lines, no layout jump when the keyboard opens | [x] | T31 | Widget tests for optimistic send, failure and retry, auto-scroll rules, and grouping |
| F26 | Notification UX. In-app banner overlay for realtime notifications and messages while the app is open (slides from the top, auto-dismisses after 4 s, swipe to dismiss, tap deep-links, light haptic, suppressed when the user is already in that chat, deduped by notification id) built with the design tokens. Push: `flutter_local_notifications` to show FCM messages in the foreground on Android; create channel `mride_default` with HIGH importance; request POST_NOTIFICATIONS on Android 13+ after an explainer; set the default channel id in the manifest; iOS foreground presentation options; tap handling through the router; app badge synced with the unread count | [ ] | T32 | Tests for banner logic and dedupe; manual checklist for Android foreground, background and terminated states; iOS foreground banner |
| F27 | Profile photo upload (replaces F05): tap the avatar on Profile -> bottom sheet (Take photo, Choose from library, Remove) with `image_picker` only (maxWidth 1024, imageQuality 85, no cropper); presigned upload per the contract with progress, size/type errors and retry; refresh `AppAvatar` everywhere; same flow in the signup photo step | [ ] | T07 (done) | Upload, replace and remove work against the backend; null avatar shows initials |
| F28 | Keyboard behaviour: tap anywhere outside a field dismisses the keyboard (global handler in the app builder, not stealing taps from buttons), scrollables use drag-to-dismiss, numeric fields (price per seat) get a Done action or toolbar | [x] | - | Widget tests pass for outside taps, preserved button taps, scroll drags and price Done on iOS and Android variants |
| F29 | Car markers like Uber: a top-down car silhouette drawn in code (Canvas to a BitmapDescriptor at the device pixel ratio, dark body, white outline and soft shadow), `flat: true`, centered anchor, rotated by `heading_deg`, selected state (larger and primary ring), no avatar or person icon. Pickup/destination pins stay distinct | [x] | - | Bitmap, heading, selection and caching tests pass. Native map rendering awaits iOS and Android device verification |
| F30 | Bottom navigation redesign, in-house and token-driven: floating pill bar with a sliding selected indicator (about 280 ms), filled/outlined icon swap, label on the selected item, badges (unread chats), haptic selection, safe-area aware, light and dark. No new package | [x] | - | Stable `nav_*` keys. Selection, unread badge, accessibility labels and narrow-device layout tested |
| F31 | Feedback components with shadcn: central `AppFeedback` helper using `ShadToaster` toasts for success, error and info (replace every SnackBar), `ShadDialog` for confirmations (leave ride, cancel ride, delete account), `ShadAlert` for inline errors; keep Stitch parity | [ ] | - | No SnackBar remains (static test); confirmations use the shared dialog |
| F21 | (amend) Ride detail shows the driver's phone with a Call button (via `url_launcher`) for joined passengers, and passengers' phones for the driver; hide the control when `phone` is null | [ ] | T29 | Phone appears only for participants |
| F24 | (amend) Connect the WebSocket with the query `?events=v2` to receive typed events (`ride_changed`, notification with unread snapshot, typed chat with `chat_kind`, `chat_id`, `client_msg_id` echo and conversation unread counts); the default connection only gets the legacy frames. Schemas are in `docs/realtime-events.md` in the backend repo; copy that file to `docs/backend/realtime-events.md` | [x] | T31 (done) | A ride created on another device appears on Home without a refresh; chat messages appear live in an open thread; the bell badge and Chats badge update instantly; no duplicates after reconnect |
| F33 | Visual fidelity pass for F29 and F30 on real devices. Render golden PNGs with the bundled fonts for the car marker (light, dark, selected, rotated 0/90/180/270) and the bottom bar (4 tabs, each selected state, badge, light, dark) into `docs/screenshots/`; compare with the Stitch references and Uber's top-down car look; adjust until: marker about 40-48 dp, clearly a car silhouette (hood, roof, mirrors), no person or avatar glyph; bottom bar floats with 16 dp side margins, 64 dp height, rounded pill, sliding indicator. List remaining differences in the handoff | [ ] | - | PNGs committed and referenced in the handoff; the operator confirms on a device |
| F34 | Profile hub per Stitch `profile settings`: avatar with a visible camera badge (opens the F27 photo sheet), a "Driver verification" row under Commute & Vehicle with a status chip (not started / under review / approved / needs attention), Recurring rides, Notification preferences, Edit profile, Vehicle, theme, Log out, Log out of all devices, Delete account (only here) | [ ] | T33 (for the status chip) | Every row opens its screen; no dead rows; hidden rows listed in the handoff |
| F14 | (unblocked by T33) Driver verification per Stitch `16_driver_verification`: stepper (Licence, RC, Insurance), per-document entry form (number, DOB for the licence, holder name, expiry), capture or gallery with `image_picker`, upload progress via the presigned flow, status mapping from T33 (processing -> Submitted, needs_review -> Under review, approved, rejected with reason, expired), neutral copy when `required` is false ("Optional: verify to earn a Verified driver badge"), no raw numbers, no review-time promises | [ ] | T33 | Works end to end against staging with the OCR sidecar and an admin approval; widget tests for each status |

## Deferred (do not start)
Live trip tracking · Google photo import · Google login.

## Open questions / blockers
- F06d: Confirm the deployed API returns a newly published one-off ride to another account for a pickup within 10 km and a departure within seven days. Record the ride ID, departure and pickup area if a fresh build still cannot find it.
- FUI-recovery: Does a fresh iPhone debug run from `frontend-redesign` show the redesigned shell and pass the Offer, navigation and Account settings steps in the latest handoff? Include the tested commit if anything differs.
- F04d-1: Does the physical iPhone on the current debug build show the new campus landing and print either `MRIDE landing tap` line? The current router passed both signed-out widget taps. Remove the temporary device prints once the handset cause is identified.
<!-- Agent records the exact question here. -->
- [Optional, operator to approve] Persist the route on the ride at creation (encoded polyline, distance, duration) so passengers read it from the ride instead of each calling the Routes API. Needs a backend task (T21). Until approved, the app computes and caches the route per origin/destination pair.

- F06/F07/F08/F09: Which Google Maps service restrictions apply to the mobile clients? Confirm the deployed configuration before routing or Places changes.
- F08/F09/F16: Refresh the contract with subscription create/list/membership/management operations. What one-off ride detail, edit/cancel and passenger roster operations may drivers and passengers use before and after joining?
- F11/F12: Are group chat receipts or server-side notification dismissal planned? Current contract supports caller mark-read. Hide receipts and dismissal until specified.
- F13: Are account deletion, notification preferences (including reminder lead time), vehicle settings and multiple vehicles planned? Hide unsupported controls.
- F14: Confirm driver-verification rollout and supply a caller-facing per-document status schema (masked number, expiry and rejection reason as permitted). Current status is aggregate. Confirm whether DOB or holder name will be accepted.
- Contract snapshot: `docs/backend/contract-changes.md` is absent. The F00 checks use `openapi.yaml`. Refresh the changelog with the next contract sync.

## Operator answers (authoritative; supersede the questions above)
- Baseline: committed on branch `frontend-redesign`, tag `baseline-pre-redesign`. The F02/F03/F04 blockers about an uncommitted baseline are resolved: reset those rows to [ ].
- [F04] Terms/Privacy URLs: config constants (`termsUrl`, `privacyUrl`, env-backed), placeholder dev values, flagged TODO before release. OTP errors: generic copy ("That code did not work. Check the latest email or request a new code.") plus 429 lock handling; no wrong/expired/locked distinction until the backend adds codes. Phone: the backend still requires `phone` until task T23; until then keep a "Mobile number" field on sign-up (deviation from Stitch, log it in docs/design/gaps.md), remove after T23; never send fake or empty phone values. Password rules: show only what the server enforces (minimum length per the contract); add uppercase/number rules after T23.
- [F06/F07/F08/F09] Maps: the existing key and `GoogleMapsLocationService` path are authoritative; do not create or change keys.
- [F08/F09/F16] The subscription and ride-operation contract is being completed in backend task T22. Until docs/backend is refreshed, derive current behaviour from the existing `RideService` and `SubscriptionService` and mark anything unverified.
- [F11/F12] Hide group receipts and server-side dismissal.
- [F13] Hide account deletion, notification preferences, multiple vehicles and unsupported vehicle settings until the contract lists them.
- [F14] Stays blocked until T22 documents the per-document driver status schema.
- First session: replace or delete the failing default `test/widget_test.dart` counter test so `flutter test` is green.
- [F24-F26] Backend tasks T31 and T32 define the events and push payloads. Build against `docs/realtime-events.md` with fakes; integrate once deployed.
- [F26/F27] The operator adds packages before these tasks: `flutter pub add flutter_local_notifications image_picker`, then `pod install`. The agent may edit AndroidManifest.xml, Info.plist and Gradle files for these plugins (core library desugaring, notification permission and channel metadata, camera and photo usage strings).
- [F30] No bottom-bar package: build the floating pill bar in-house with theme tokens.
- [F27] No image cropper. The backend resizes avatars to a square.
- [F21/F27/F14] `image_picker` and `flutter_local_notifications` are installed by the operator (confirm in pubspec.yaml; if missing, list them under Open questions and stop).
- [F24] Use the typed WebSocket (`?events=v2`) only after it is deployed; keep the 30-second fallback refresh and pull-to-refresh.
- [F14] Driver verification is OPTIONAL for the pilot (REQUIRE_DRIVER_VERIFICATION stays false). Approvals are done by the operator through the T34 tool.
- [Order] Now: F24, F25, F27, F31 (no new backend needed). After backend T29 and T32 are deployed: F21, F26, F34. After T33: F14. Then F33.
- [Privacy] Phone numbers are shared only between confirmed co-travellers.


## Handoff notes (newest first; one entry per session)

### F25 — optimistic chat and thread layout

- One-off and recurring chats show outgoing messages immediately, match the HTTP response by `client_msg_id` and reuse that ID on Retry. The server uses this ID for correlation. A retry after a timeout may create a duplicate if the first send was stored. The thread shows Sent after server acknowledgement. Per-recipient receipts are undocumented.
- The reversed thread stays at the latest message while composing and preserves the reader’s position when new messages arrive while reading older ones. The New messages button jumps to the latest. Sender groups have tails and local date separators. All 94 tests passed, including both send payloads, retry, scroll and keyboard insets, grouping and copy. Analysis reported 10 existing infos.
- Device check in light and dark. Open a ride chat, type six lines and check the keyboard leaves the latest bubble visible. Send, feel the haptic, and check for one Sent bubble. Scroll back, send from a second account, and tap New messages. Long-press a bubble to copy it. Disconnect, attempt a send, reconnect and tap Retry. Repeat in a recurring chat. Device checks are pending.

### F24 — typed realtime updates

- The app shell opens one authenticated socket with `?events=v2`. Home and My Rides refetch after a 500 ms event debounce. The bell uses unread snapshots, chat rooms and badges refresh on new messages, and open threads append messages scoped by ride type and ID.
- The 30-second foreground Home refresh and pull-to-refresh remain available. Reconnect and resume refetch visible data. Fake frames exercised the production Home route, including the nearby and My Rides requests and bell change without navigation. The full suite passed with 90 tests and 10 existing analyzer infos.
- On two test devices, open Home on one and publish an offer from the other. Check the new ride appears, then send a chat message and check the open thread, chat preview and badges. Restart the socket to test recovery. Device checks are pending.

### 2026-12-14 — F30 — floating tab bar

- The in-house pill uses Stitch tokens, a 280 ms selected indicator, reduced-motion support, filled and outlined icons, haptic selection and accessible tab labels. The Chats badge adds unread messages from `GET /chat/unread-count` and the recurring chat list. It refreshes on shell entry, tab taps, app resume and return from a thread.
- All 88 Flutter tests passed. Navigation tests checked the animation, selected label, badge count and thread return. The dark-theme layout test covered a 320dp screen, doubled text size and the bottom safe area. Analysis reported the 10 existing info findings outside the changed files.
- Device check in light and dark. Switch the four tabs, check the pill clears the bottom gesture area and feel selection feedback. Open an unread ride or recurring chat and return to verify its count updates. Enable reduced motion and switch tabs again.

### 2026-12-14 — F29 — car markers

- Home renders top-down dark cars with white outlines, soft shadows and a larger primary ring on selection. Car bitmaps are cached by device pixel ratio and ring colour, and markers remain centered and rotated by the API heading.
- All 86 Flutter tests passed. The renderer test checked decoded bitmap size and ring colour, flat anchoring, heading, tap and concurrent cache reuse. Analysis reported the 10 existing info findings outside the changed files.
- Device check on iOS and Android in light and dark. Open **Home → Request** with a matching ride, compare the car direction with its route, then tap the car and card in turn to check the larger ring, card selection and distinct route pins.

### 2026-12-14 — F28 — keyboard dismissal

- The app builder dismisses the focused field on outside taps through Flutter's text-field action. Scroll views inherit drag-to-dismiss. Offer price has both a keyboard Done action and a tappable check icon for numeric keypads.
- All 85 Flutter tests passed. Analysis reported the 10 existing info findings outside the changed files.
- Device check in light and dark. Open **Home → Offer**, choose a route, focus **Price / seat**, and dismiss with the check icon, an outside tap and a scroll drag. Confirm the price stays entered and tapping another control still performs its action.

### 2026-12-12 — F06d — cross-account ride discovery

- Home now sends the pickup, 10 km radius and seven-day window as query parameters to `GET /rides/nearby`. Home leaves the default destination unset and keeps the API's matching and ordering. Valid results with a missing driver phone or profile coordinates now parse.
- Added **Refresh rides** to the nearby sheet and retained the last results on refresh failure. One-off publishing still uses the existing API and UTC departure timestamps. Recurring offers belong in Recurring rides.
- All 81 Flutter tests passed, including the mocked driver-to-passenger regression and the refresh control. Analysis reported 10 existing info findings outside the changed files and no warnings.
- Two-account retest on the same backend and current build. Keep account B on **Home → Request** with its pickup within 10 km of the test ride. From account A, publish two rides with **Repeat** off, one later today and one two days out. Tap **Refresh rides** on B and verify both cards, then open one to check its departure time.

### 2026-12-12 — FUI-recovery — redesigned checkout and device fixes

- The shared checkout was on `main` at `9ff9c9c`, which runs the legacy screens and top-right logout. Switched to `frontend-redesign` before applying the fixes. Four tracked edits from `main` are preserved in the stash named `Preserve main working changes before UI recovery`. The sign-in API endpoint already matches the saved local change.
- Home keeps the Stitch controls available when loading fails. Offer opens the existing ride form immediately. The themed menu uses the same routes as the bottom tabs and also opens Notifications, Recurring rides and Account settings. Both logout actions are in Account settings. Sign-in eligibility remains server-controlled.
- All 80 Flutter tests passed. Widget tests opened the Offer location picker after a Home load failure, reached each menu route and exercised both sign-out actions. Flutter analysis reported the 23 baseline findings, all outside the changed files. iPhone verification is pending.

**Physical iPhone retest**

1. Stop the previous run. From this checkout, confirm `git branch --show-current` prints `frontend-redesign` and note `git log -1 --oneline`. Connect and unlock the iPhone, run `flutter devices`, then `flutter run -d <iphone-id>`.
2. Sign in using an account you control and check the Home map with Request and Offer, the notification bell and bottom tabs for Home, My Rides, Chats and Profile.
3. Tap **Offer** and look for the **Offer a ride** sheet with **Pickup**, **Destination** and **Continue**. Open a location picker and return without publishing. Tap **Request**, then **Offer** again. Confirm the sheet follows the selected mode. If Home shows a Retry state, check that Offer still opens.
4. Tap the menu icon on Home. Open **My Rides**, **Chats**, **Profile**, **Notifications**, **Recurring rides** and **Account settings**, returning to Home between checks. Repeat the Offer and menu checks with **Profile → Dark theme** enabled.
5. From **Profile → Account settings**, scroll to **Log out** and **Log out of all devices**. Open the all-devices confirmation and cancel, then use **Log out** and expect the sign-in screen.

### 2026-12-12 — F04d-5 — physical iPhone checklist

1. On the Mac, run `git branch --show-current` and `git log -1 --oneline`. Confirm the branch is `frontend-redesign` and includes all F04d commits. Connect the iPhone, unlock it, run `flutter devices`, then run `flutter run -d <iphone-id>` from the repository. Stop any previous run and launch this debug build with the terminal attached.
2. If already signed in, log out from Profile. Return to the screen showing the campus illustration, “Share your commute. Split the cost.” and both faculty actions. If a different welcome screen appears, capture its title and the branch and commit you ran.
3. Scroll if needed and tap **Sign in with faculty email** once. Expect `MRIDE landing tap → /sign-in`, GoRouter navigation to `/sign-in`, and the **Welcome back** form. Return using the back arrow. Tap **Create faculty account** once. Expect `MRIDE landing tap → /sign-up`, GoRouter navigation to `/sign-up`, and the **Create faculty account** form. If either tap fails, record the visible screen before and after, whether the tap line printed, and the next router line. Do not include credentials.
4. At the default text size, focus an email or password field. Check the label above it, icon and text inset, rounded outline, and blue focus border and ring. Increase text size under **Settings > Accessibility > Display & Text Size > Larger Text**, reopen MRIDE, and repeat on Sign in, Sign up and **Forgot password?**. Check that fields grow, remain editable, and scroll clear of the keyboard. Repeat a focus check in dark mode.
5. In Sign in, enter a well-formed outside-domain email you control and a password, then submit once. Expect a request followed by **Use an eligible MRIIRS faculty email** if the server rejects the domain. A syntactically malformed address should show **Enter a valid email address** before submission. Repeat the outside-domain check in recovery if using a test account.
6. Check that Sign in has no Mobile number field and Sign up still shows it. In a test environment with the current signup contract, submit a valid faculty test account with a real test mobile number and consent. If the server replies with a legacy validation error, expect friendly inline feedback without internal type or field names.

All 76 tests passed. Analysis reported the existing 23 issues. The widget suite exercises the real router and both signed-out CTAs. No physical device was tested. The batch remains open for the handset root cause. Keep the debug tap prints until the device trace identifies it, then remove them.

### 2026-12-12 — F04d-4 — safe errors and optional phone payloads
- Structured errors preserve the code, safe message and retry wait. Legacy raw errors and internal validation details fall back to friendly text. Both request models omit blank or absent phone numbers.
- All 76 tests passed. Analysis reported the existing 23 issues. Tests exercised both wire error shapes and omitted, blank and supplied phone values.
- Signup still presents and validates Mobile number because the current signup contract requires it. Sign-in remains email and password only.

### 2026-12-12 — F04d-3 — server-owned email eligibility
- Sign in, Sign up and recovery validate email shape only. `MRIDE_INSTITUTE_DOMAIN` supplies the shared placeholder. Auth maps `email_domain_not_allowed` to the faculty eligibility message.
- All 73 tests passed. Analysis reported the existing 23 issues. Mocked sign-in and recovery requests verified that an outside-domain address reaches the API.
- iPhone check: submit a valid outside-domain test email and confirm the form waits for the response and then shows the server-policy message.

### 2026-12-12 — F04d-2 — shared inputs complete
- Updated AppInput across auth and recovery with a 48dp minimum, 16sp text, 12sp semibold label, 12dp radius, 1dp border and soft primary focus ring. Leading-icon fields start text at 48dp.
- All 72 tests passed. Analysis reported 23 existing issues. Widget tests checked geometry and focus at standard size and editable growth at doubled text size in dark mode.
- iPhone check: inspect and focus email/password across Sign in, Sign up and recovery at standard and larger text sizes.

### 2026-12-12 — F04d-1 — landing routing instrumented
- Traced both callbacks: enabled without Bloc gating, no covering Stack or IgnorePointer on the landing, registered signIn/signUp names, and no auth-entry redirect. Only one welcome landing is registered. Both taps worked before the patch in real-router widget tests at 375 × 667.
- Landing now uses explicit top-level named navigation. Debug builds print `MRIDE landing tap → /sign-in` or `/sign-up` and GoRouter diagnostics. The physical failure has not been reproduced, so the temporary prints remain pending device evidence.
- All 70 tests passed. Analysis reported the existing 23 issues and no new findings. On a debug iPhone build, check that the campus illustration and both faculty actions are visible, then compare each tap with the logs and destination.

### 2026-12-11 — F09 — Ride detail screen with all variants complete
- Added `RideDetailCubit` and `RideDetailScreen` (`/rides/:rideId`), wired Home (`Details`) and My Rides (`View ride`) to push `/rides/:rideId` with `RideData` extra (falling back to `RideService.findRideById` over `/rides/my`, `/rides/active`, `/rides/all`, and showing a clean `"Ride not found"` state when inaccessible). Implemented all lifecycle variants (`notJoined` with Join confirm + `Idempotency-Key`, `joined` with Stitch `"Leave this ride?"` confirm + `Open ride chat` + `GET /rides/{id}/driver-verification`, `driver` with `Start ride` -> `Complete ride` + `Cancel ride` via `DELETE /ride/{id}/delete`, `full` disabled, and `completed`/`cancelled`/`expired` read-only), cached route polyline via `RoutePolylineCache`, verbatim API `masked_plate` (never client-masked), `"Verified driver"` only when `verified == true`, and `joined_users` avatars without department/colour/ratings.
- All 68 tests passed (6 new F09 cubit + widget tests in light/dark mode); `flutter analyze` stayed at 23 baseline issues with 0 new warnings. Simulator: tap a ride from Home or My Rides in light/dark mode, verify route banner + status chip, test Join confirm -> masked plate & `"Verified driver"` chip, test Leave confirm dialog, test driver Start/Complete/Cancel controls, and test an inaccessible deep link `/rides/999999`.
- F08 and F09 complete on `frontend-redesign`. Note: user's refreshed `docs/backend/openapi.yaml` and `docs/backend/contract-changes.md` remain untouched in the working tree.

### 2026-12-11 — F08 — Create ride progressive flow complete
- Rebuilt Home's Offer flow (`CreateRideCubit` + `RideOfferForm`) with Route -> Details -> Review -> Success steps, cached route polyline preview + distance/duration pill (`RoutePolylineCache` + `getDistanceMatrix`), date/time picker, Repeat toggle + weekday selector creating a recurring subscription (`POST /subscription/create`) with its chat room, seats 1–8 stepper, driver-entered INR price per seat (no "Fair split" badge), vehicle make/model + plate (no colour), `Idempotency-Key` on one-off creation, and clear error cards for `403 driver_not_verified`, `403 avatar_required`, `403 email_verification_required`, and offline.
- All 62 tests passed (3 new F08 cubit + widget tests in light/dark mode); `flutter analyze` stayed at 23 baseline issues with 0 new warnings. Simulator: switch Home to Offer, pick route via Plan your route, verify distance/duration pill and polyline, configure departure/Repeat/seats/price/vehicle, review, and publish.
- Next up: F09 (Ride detail screen per Stitch with all variants, cached route, API `masked_plate`, conditional `"Verified driver"`, and not-found state).

### 2026-12-11 — F07b — Places Autocomplete (New) with debounce, session tokens, cancel and attribution complete
- Added Places Autocomplete (New) + details-on-selection (`autocompletePlaces`, `fetchPlaceDetails`, `generatePlacesSessionToken`, Faridabad/NCR bias, legacy fallback on 403/404) in `lib/core/services/location.dart` using the existing key. Updated `LocationSearchCubit` and `LocationSearchScreen` with 200ms debounce, session-token reuse/rotation, in-flight HTTP cancellation + sequence out-of-order guard, instant local-first matches merged above network predictions, `"Powered by Google"` attribution when predictions are displayed, and offline/error retry.
- All 59 tests passed (4 new F07b tests for debounce, stale-request cancel, out-of-order ignoring, session token lifecycle, local-first merge, and Google attribution); `flutter analyze` has 0 new issues (23 baseline issues). Simulator: open Plan your route from Home, type a Faridabad address, verify local matches appear immediately, `"Powered by Google"` shows under network predictions, keyboard never hides results, and selecting a place fetches details once and returns to Home.
- F06 and F07 batch complete. Clean working tree on `frontend-redesign`.

### 2026-12-11 — F07a — Full-screen location search UI complete
- Added full-screen `LocationSearchScreen` (`/location-search`), `PlacesRepositoryImpl` (`GET /places/saved`, `/places/recent`, `/places/campus` with 404 handling), `LocationSearchCubit`, and `PlaceItem`, plus wired Home's `RideSearchBar` to push `/location-search`. Includes two pinned fields, saved/campus quick chips, `"Use current location"` with permission notice, single scrollable result list, `"Choose on map"` pin picker, and loading/empty/error/offline states.
- All 55 tests passed (2 new F07a widget tests in light/dark mode); `flutter analyze` stayed at 23 baseline issues with 0 new warnings. Simulator: tap Pickup or Destination on Home to open full-screen Plan your route, test Use current location, campus/saved/recent rows, and Choose on map.
- F07 is split into F07a (done) and F07b (Places Autocomplete with 200ms debounce, session tokens, stale-request cancel, local-first merge, details on selection, and Google attribution). Proceeding to F07b next.

### 2026-12-11 — F06c — Cached route polyline and straight-line fallback complete
- Added `RoutePolylineCache` (`lib/core/services/route_polyline_cache.dart`) with per-pair in-memory caching, in-flight deduplication, and 2-point straight-line fallback on Directions failure; wired `GoogleMapsLocationService.getRoutePoints` and `HomeCubit.selectRide` (never invoked on `onCameraMove`/pan). `HomeScreen` renders the selected ride polyline using theme tokens (dashed on fallback).
- All 53 tests passed (4 new F06c cache + cubit tests); `flutter analyze` stayed at 23 baseline issues with 0 new warnings. Simulator: tap a ride card or marker on Home to fit/draw its route line, pan the map (confirm no redraw flicker), and test offline to verify dashed straight-line fallback.
- F06 is complete. Next up: F07a (full-screen location search UI with saved, recent, campus rows, and "Use current location").

### 2026-12-11 — F06b — Home car markers, idle pulse, time chip and card-marker sync complete
- Added `HomeCarMarkerRenderer`, `buildCarMarkerSpecs`, and `buildIdlePulseCircles` in `lib/features/home/presentation/home_car_markers.dart` rendering top-down car markers rotated by `heading_deg`, unrotated local time chips, and idle pulse circles capped at 20 animated markers (disabled under reduced motion). Wired bidirectional sync in `HomeScreen`, `HomeCubit.selectRide`, and `NearbyRidesSheet` (tapping a marker selects/scrolls its card; tapping a card selects its marker and pans the map).
- All 49 tests passed (3 new F06b tests); `flutter analyze` stayed at 23 baseline issues with 0 new warnings. Simulator: open Home with rides, verify rotated car icons + time chips + subtle pulse circles, tap a marker to highlight/scroll its card, and tap a card to pan the map.
- Next up: F06c (cached route line for the selected ride with straight-line fallback, never on pan).

### 2026-12-11 — F06a — Home layout and draggable nearby sheet complete
- Rebuilt Home (`HomeScreen`, `HomeTopBar`, `RideSearchBar`, `NearbyRidesSheet`, `home_ride_items.dart`) with Stitch Request/Offer segmented control + notification bell, single editable pickup/destination card with swap, draggable nearby sheet pinning own rides first with Driver/Passenger role chips, price per seat (no ratings/department/colour), loading skeletons, offline banner, and empty state ("Offer a ride"). Parsed `heading_deg`, `distance_m`, `my_role`, and `avatar_url` in `RideService`.
- All 46 tests passed (6 new F06a unit + widget tests in light/dark mode); `flutter analyze` stayed at 23 baseline issues with 0 new warnings. Simulator: open Home in light/dark mode, switch Request/Offer, drag the nearby sheet, check empty state / join confirmation, and verify pickup prefill + swap.
- F06 is split into F06a (done), F06b (map car markers, idle pulse, time chip, card-marker sync), and F06c (cached route polyline with straight-line fallback). Proceeding to F06b next.

### 2026-12-11 — F13b — Profile tab and Account settings complete
- Built `ProfileScreen` (`/profile` inside the bottom-nav shell) with faculty identity card (`AppAvatar`, `Verified faculty` only when `email_verified`), Recurring rides entry, saved places as readable addresses (no raw coordinates), live `Dark theme` switch backed by `ThemeCubit`, and `Log out` / `Log out of all devices` with confirmation. Rebuilt `SettingsScreen` (`/settings` pushed route) with single Edit profile, phone verification, and password update forms. Hid Delete account, Notification preferences, Privacy & SOS, vehicle settings/colour, ratings, and department per Operator answers.
- All 40 tests passed (2 new F13b widget tests in light/dark mode); `flutter analyze` stayed at 23 baseline issues with 0 new warnings. Simulator: open Profile tab, toggle Dark theme, open Recurring rides and Edit profile, verify no raw coordinates or hidden controls appear, and test Logout / Log out of all devices.
- Batch complete (F03, F10, F12, F11, F13). Clean working tree on `frontend-redesign`.

### 2026-12-11 — F13a — ThemeCubit and Settings data/cubit layer complete
- Added `ThemeCubit` (persisting light/dark choice in `SharedPreferences` and wired into `ShadApp.router` in `lib/main.dart`), `SavedPlace`, `avatarUrl`/`emailVerified` on `SettingsUserProfile`, and `getSavedPlaces()`, `logout()`, and `logoutAll()` in `SettingsRepositoryImpl`/`SettingsCubit`.
- All 38 tests passed (2 new unit tests for `ThemeCubit` and `SettingsCubit`); `flutter analyze` has 0 issues in touched files.
- F13 is split into F13a (done) and F13b (`ProfileScreen`, `SettingsScreen`, router wiring, and widget tests). Proceeding to F13b next.

### 2026-12-11 — F11 — Chats list and group thread complete
- Rebuilt `ChatListScreen`, `ChatScreen`, `ChatCubit`, and `ChatService` with Active/Expired tabs, route/role/status/`Repeats` chips, `AppAvatar`, unread counts, group thread header, sender names on incoming bubbles, quick replies (`On my way`, `Running 5 min late`, `At pickup point`), optimistic sending/failed/retry, and read-only banner backed by `can-send`. Hid double-tick read receipts and replaced "Live" with "In progress" per Operator answers/`gaps.md`.
- All 36 tests passed (4 new chat tests in light/dark mode); `flutter analyze` dropped to 23 baseline issues with 0 new warnings. Simulator: open Chats, toggle Active/Expired, open a ride thread, tap a quick reply, and verify an expired thread is read-only.
- Next up: F13 (Profile and Account settings per Stitch, hiding unsupported controls per Operator answers).

### 2026-12-11 — F12 — Notifications inbox complete
- Rebuilt `NotificationsScreen`, `NotificationsCubit`, `NotificationRepositoryImpl` (`GET /notifications?group_chat=true`), and `NotificationEntity` with Today/Earlier grouping, typed icons, grouped-chat mark-read across `grouped_ids`, `timestamp_unknown` age suppression, deep-link routing via `DeepLinkResolver`, and live badge sync. Server-side dismissal stays hidden per Operator answers.
- All 32 tests passed (3 new notification tests in light/dark mode); `flutter analyze` has 0 new warnings (25 baseline issues). Simulator: open Notifications from the bell, verify Today/Earlier grouping and local timestamps (no weeks), tap a grouped chat item to mark read and open chat, and test Mark all read.
- Next up: F11 (Chats list and group chat thread per Stitch).

### 2026-12-11 — F10 — My Rides tab complete
- Rebuilt My Rides (`HistoryScreen`, `HistoryCubit`, `RideService.getRideHistory`) with Created, Joined, and History tabs, role/status filters, cursor pagination (`Load more`), Stitch cards, `NotificationBellButton`, and loading/empty/error/offline states. Replaced "Live now"/"Open live trip" with "In progress"/"View ride" and omitted fake co-traveller avatars per `gaps.md`.
- All 29 tests passed (3 new cubit + widget tests in light/dark mode); `flutter analyze` has 0 new warnings (25 baseline issues). Simulator: open My Rides in light/dark mode, switch Created/Joined/History, filter History by role and status, tap Load more, and check empty/leave dialogs.
- Next up: F12 (Notifications inbox with grouped Today/Earlier, `group_chat=true`, typed icons, deep-link on tap, mark all read).

### 2026-12-11 — F03b — drawers removed and shell destinations wired
- Removed `drawer:` and hamburger menu controls from all 7 feature screens (`HomeScreen`, `HistoryScreen`, `ChatListScreen`, `ChatScreen`, `SettingsScreen`, `NotificationsScreen`, `SubscriptionScreen`) and replaced inbox buttons with `NotificationBellButton`. Added Back navigation on pushed screens and Recurring rides (`/subscriptions`) + Log out entries on Profile/Settings.
- All 26 tests passed; `flutter analyze` stayed at the baseline 1 warning and 25 infos with 0 new issues. Simulator: open Home, My Rides, Chats, and Profile via the bottom nav in light/dark mode; verify no drawers remain, tap the bell to open Notifications and pop back, and open Recurring rides from Profile.
- F03 is complete. Next up: F10 (My Rides tab: Created / Joined / History with cursor pagination and status filter).

### 2026-12-11 — F03a — app shell, bottom nav, notification badge and deep-link stub complete
- Added `AppShell`, `NotificationBellButton`, `NotificationBadgeCubit` (`GET /notifications/unread-count`), `DeepLinkResolver`, and `RideDeepLinkStubScreen` (`/rides/:rideId`), and wired `ShellRoute` in `app_router.dart` for Home (`/home`), My Rides (`/history`), Chats (`/chat`), and Profile (`/profile`, `/settings` alias).
- All 26 tests passed (4 new shell/routing/deep-link tests in light and dark mode). Analysis reported the baseline 1 warning and 25 infos with no new findings. Simulator: sign in, tap all four bottom-nav tabs, verify smooth tab switching without Lottie splash delays, and open `/notifications` from the bell.
- F03 is split into F03a (done) and F03b (remove drawers from all 7 legacy screens and wire `NotificationBellButton` + Recurring rides entry). Proceeding to F03b next.

### 2026-12-10 — F04c — OTP and recovery complete
- Rebuilt six-box email verification and aligned linear recovery to the auth layout. Reads `Retry-After`; a 429 without a header uses a 30-second local wait. Sign-in checks verification via `GET /me`.
- All 22 tests passed. Analysis reported the pre-existing warning and 25 infos. Simulator: complete signup, paste the latest code, and check resend, generic rejection and successful navigation. Then test both recovery steps.
- Retained the existing optional pickup setup through the auth repository and explained location permission before prompting. OTP routing carries only the account email and uses the stored session for API calls.

### 2026-12-10 — F04b — signup complete
- Rebuilt signup with Stitch inputs and the existing auth repository. Consent, first/last name, faculty email, a real mobile number and matching passwords of at least eight characters are required.
- All 21 tests passed. Analysis reported the baseline warning and 25 infos. Simulator: try signup from the landing page, check both consent links and invalid inputs, then submit a faculty account to open verification.
- Mobile number is the approved Stitch deviation until T23. Configure the approved `TERMS_URL` and `PRIVACY_URL` values before release.

### 2026-12-10 — F04a — Stitch landing and sign-in complete
- Reused the existing F04a tag and completed the visual pass. Landing uses local campus artwork and supported trust cards. Sign-in uses shared inputs, accessible password controls, inline errors and the server rate-limit wait.
- Full Flutter test suite passed all 20 tests. Analysis reported the existing warning and infos and one new braces lint, corrected before checkpoint.
- Simulator: open the app signed out, check both landing actions, then verify Sign in, Forgot password, password visibility and inline validation on a short screen.

### 2026-12-10 — F04a — email-only sign-in complete
- Removed phone from the sign-in form and request, retained the signup phone field, and added the configured faculty-domain hint and validation. Passwords are sent untrimmed.
- Two targeted and all 20 full-suite tests passed. Analysis reported the existing unused-variable warning and 25 infos. Simulator: open Sign in on a narrow screen, check the email and password fields and Forgot password entry, then try a non-faculty address.
- Remaining F04 work includes the Stitch visuals, landing, signup consent and password guidance, OTP handling and typed sign-in error feedback. F03 is open following the baseline reset.

### 2026-12-10 — F02c — WebSocket recovery complete
- WebSocket close 4401 now uses the same refresh as Dio. Reconnect uses the rotated access token in the Authorization header, and an already-completed HTTP rotation is reused. Removed token and payload logging.
- Eleven targeted and 18 full-suite tests passed. Analysis reported the existing `ridesJson` warning and 25 infos, with no new findings. Simulator: sign in and leave a chat open through access expiry. Verify that chat messages resume. Then repeat with a revoked refresh session and verify sign-in.
- Login-persistence finding: frontend defects confirmed. Signup dropped the refresh token and cold start previously checked token presence only. Backend involvement remains unverified. No live backend or simulator session was used.

### 2026-12-10 — F02b — secure storage and startup restore complete
- Store the token pair in one secure record and migrate old SharedPreferences tokens. Startup validates through `GET /me` before Home or WebSocket connection. A temporary restore error offers retry while keeping credentials.
- Eight targeted and 15 full-suite tests passed. Full analysis reported the existing unused-variable warning and 25 infos, with no new findings. `test/widget_test.dart` already contains the passing F01 replacement.
- Old startup trusted token presence alone, another confirmed frontend persistence defect. Backend contribution remains unverified. Simulator: sign in, relaunch, confirm Home opens on a valid session, then relaunch offline to check the retry state. Platform Keychain/Keystore behavior awaits that check.

### 2026-12-10 — F02a — interceptor complete
- Resumed on `frontend-redesign` from the committed baseline. Reopened F02/F03/F04 and removed superseded questions. F02 moves to in progress with this checkpoint.
- Added rotation opt-in, paired token writes, single-flight refresh, one replay on expiry and sign-out on invalid credentials or failed rotation. The older direct signup flow saved only the access token. That is a confirmed frontend contribution to login-persistence failures. This pass did not verify a backend failure.
- Five targeted tests and 12 full-suite tests passed. Full analysis found the existing `ridesJson` warning and 25 baseline infos, plus one new braces lint corrected afterward. Secure storage, startup validation and socket reconnect follow in F02b/c.

### 2026-12-09 — F04 — recovery checkpointed, signup and OTP blocked
- Added the Sign in entry to `/account-recovery` and the email → code/password → confirmation flow. Uses the documented recovery requests and honours `Retry-After` on rate limits. The Stitch tab switcher became a linear step indicator, and reset includes the code required by the API.
- All 7 tests passed, including the recovery flow and the rate-limit guard. Full analysis reported the existing `ridesJson` warning and 25 infos, with no new findings. Simulator check: Sign in → Forgot password? → enter a faculty email → follow the code and password prompts.
- Signup's existing consent labels have no link targets. Distinct wrong, expired and locked OTP states need documented outcomes or approval to use generic feedback. Landing, email-only sign-in styling and the remaining signup and OTP work are pending. Batch stopped here with F05 and F06 queued.

### 2026-12-09 — F03 — blocked on the committed navigation baseline
- Confirmed the Stitch shell uses Home, My Rides, Chats and Profile with a notification bell. The contract defines `GET /notifications/unread-count` for the badge.
- The current Home, History, Chat, Settings, Notifications and Subscriptions screens use drawer navigation. The last five feature directories are untracked and their router wiring is an existing local edit. Neither main nor the local origin/main ref contains those feature routes. Replacing the drawers and keeping the existing destinations working requires a reviewed baseline for these files before a task-only checkpoint can be made.
- Baseline verification passed all 5 tests. Analysis reported 1 existing unused-variable warning and 25 infos. The shell implementation and route tests remain pending. F04 and F05 were not started.

### 2026-12-09 — F02 — blocked on the committed app baseline
- The working tree has an untracked `lib/core/services/websocket.dart`, plus existing edits to app startup, DI, auth, Dio and package manifests. The committed baseline has no WebSocket service or app integration.
- F02 must handle close code 4401 inside the current WebSocket path. A Git checkpoint for that path would also capture pre-existing app work. Resume from a reviewed commit or branch that includes that baseline.
- Reviewed the `GET /me`, refresh and WebSocket contract. F02 implementation and its mocked-Dio checks remain pending. No login-persistence diagnosis was verified. F03 remains queued.

### 2026-12-09 — F01 — design foundation complete
- Added the Stitch palette and type scale, spacing, shape and motion tokens, bundled the three OFL fonts, and added the shared widgets and local time formatter. Elapsed minutes/hours take precedence for the first 24 hours, including across midnight. Older dates use Yesterday or a calendar date.
- All 5 tests passed, including widget rendering and controls in both themes and formatter boundaries. Formatting passed for the 5 touched Dart files. Full analysis found the existing unused `ridesJson` warning and 25 infos, with no findings in F01 files.
- Simulator (light): launch and open Sign in, check the input, button, and text styles at normal and increased device text size. Shared component coverage in light and dark comes from widget tests. The app currently fixes startup to light, and screen-specific wiring and visual parity follow their owning tasks.

### 2026-12-09 — F01 — documentation pass complete
- Rechecked the architecture, stack and 18 Stitch exports against the working tree and contract. Updated screen mappings, the campus and push contract notes, token assumptions and formatter boundary. The F01 design foundation row stays open for the implementation.
- `flutter analyze` exited 1 with 1 warning (`unused_local_variable` for `ridesJson`, `lib/core/services/ride.dart:218`), 25 infos and 0 errors. `flutter test` exited 1 with 0 passed and 1 failed. The existing counter smoke test expects a “0” widget at `test/widget_test.dart:19`. Both outcomes match F00.
- This pass changed documentation only. Light and dark simulator checks apply when the shared themes and components are implemented.

### 2026-12-09 — F00 — complete
- Verified 18 Stitch pairs and their shared token block. Added the architecture and canonical design inventory, checked screen routes and backend contracts, and recorded outstanding decisions above and in `docs/design/gaps.md`.
- Baseline on the existing working tree: `flutter analyze` exited 1 with 1 warning (unused `ridesJson` in `lib/core/services/ride.dart:218`), 25 infos and 0 errors. `flutter test` exited 1 with 0 passed and 1 failed. The existing counter smoke test expects a “0” widget that `MyApp` does not render (`test/widget_test.dart:19`).
- Docs-only parity review. Simulator checklist waits for the first UI task. Proposed Flutter routes and Shad role mappings are documented for that implementation. Pre-existing app changes and staged files are outside F00.

<!-- Format:
### YYYY-MM-DD — F## — status
- Done:
- Files touched:
- Parity deviations from Stitch:
- Simulator checklist (steps the user should follow):
- Next session should know:
- Open questions:
-->
