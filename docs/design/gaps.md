# Stitch gaps and contract checks

Status key: **FIX** = change when implementing (do not copy from Stitch) · **HIDE** = do not build until the backend/product supports it · **DECIDE** = resolve with the operator before building the affected behaviour · **MISSING** = no Stitch screen yet (use `docs/design-spec.md` as fallback)

## A. Factual corrections (FIX)
| Where | Stitch shows | Use instead |
|---|---|---|
| `sign in/signin`, `profile settings/profile settings` | `...@mriirs.edu.in` (the later screens already use `mriu.edu.in`) | The institute domain is `mriu.edu.in`. Read hints from config |
| Landing, System states (empty) | Hotlinked remote illustration with a gate sign reading "CITY UNIVERSITY" | Bundle a local asset with neutral text. Never load design-time image URLs at runtime (all `lh3.googleusercontent.com` images are placeholders, including the avatars) |
| Landing trust chips | "Campus ID", "SOS & Share" | Use "Verified faculty email" and "Chat with co-travellers". Remove "Fair split" from Landing and Offer under the operator’s price decision |
| Home Request and Offer | Mode switch and notification bell above the map | Add a Home menu button beside the mode switch per the device feedback. The four Stitch bottom tabs stay the primary navigation. The menu also links to Notifications, Recurring rides and Account settings |
| Home Request | Filters beside the nearby ride count | Use a Refresh rides control in this slot to pick up new offers. Expose filters only when their fields are defined |
| Primary tab bar | Edge-to-edge bar with four visible labels | Use F30's floating pill and sliding selection. The selected tab shows its label, and every tab retains a screen-reader label. Chats shows the total unread messages in one-off and recurring chats |
| Chat thread | Individual bubbles and double ticks | Group consecutive messages by sender, add date separators and show a New messages button while the reader is scrolled back. Show Sent after the send response confirms the message. Per-recipient receipts are undocumented |
| Offer a ride | Price per seat without keyboard controls | Show a Done control while the price field has focus so users can dismiss the numeric keypad |
| Profile | Log out at the bottom of the Profile tab | Place Log out and Log out of all devices in Account settings. Link to it from Profile and the Home menu |
| Notification times | "2m", "1h", "Yesterday", "Oct 28" | Keep. Formatter: < 1 h "12m", < 24 h "5h", yesterday "Yesterday", else date (year if not current). Never weeks |
| Sign up footer | "Already verified? Sign in" | "Already have an account? Sign in" |
| Sign up | No Terms of Service / Privacy Policy consent (the old app had it) | Keep the consent checkbox with links per F04. Use the environment-backed policy links per the operator answer. Replace dev URLs before release |
| Forgot / reset password | "Forgot | Reset" shown as freely switchable tabs; the Reset step has new-password fields but NO code field | Build as a linear two-step flow: email -> (code + new password + confirm). The reset step includes the six-character code input. See section C for the request shape |
| Vehicle helper text | "Only the last 4 digits are shown to passengers" | Use `masked_plate` verbatim (for example `****0123`) for eligible joined passengers. Copy: "Passengers see a masked plate when available" |
| Driver verification | Full licence number shown ("DL-HR51-2019004812") | `GET /driver/status` returns aggregate status only. Accept a document number for submission and keep it out of status UI and persistent storage |
| Driver verification | "Usually verified within 24 hours" | Do not promise a review time. Use “Submitted for review”. The contract does not guarantee a notification for every review event |
| Driver verification | "Required before offering rides" | True only when `REQUIRE_DRIVER_VERIFICATION` is on. Use neutral copy ("Verify your vehicle documents") unless the API tells the app the gate is active |
| Ride detail | Chip "RC verified" | Use "Verified driver" bound to the contract's `verified` flag. Never claim a verification the API did not report |

## B. Features shown that are unsupported or out of scope (HIDE)
| Where | Element | Reason |
|---|---|---|
| Sign in | "Sign in with phone OTP" and the OR divider | Login is email + password only |
| My Rides | "Open live trip" | Live tracking is deferred. Show "View ride" |
| Profile | "Privacy & SOS contacts" | No SOS backend. Rename "Privacy" or hide |
| Landing | "SOS & Share" chip | See A |
| Home, Chats, Ride detail, Profile | Driver "4.9 ★" ratings | No rating system. No rating field in the contract |
| Home, Ride detail, Profile, Edit profile | Department ("CSE", "Mechanical Dept", Department field) | No department field is documented. Hide until supported |
| Vehicle form, ride cards, profile, ride detail, chat samples | "Colour" field and "(Silver)" suffixes | DECIDED: colour is removed. Show make/model (name) and plate only |
| Driver verification | "Faculty ID card: Submitted" row | Only three documents exist: licence, RC, insurance |
| Driver verification | "Contact campus transport desk" button | Hidden by default (no real contact exists). Show only if the operator supplies one |
| System states (offline) | "Showing your saved rides" | Use "You are offline. Reconnect to book or message" |

Additional **HIDE/FIX** items from the export review:
- Chats, chat thread and ride detail: distinguish verified faculty from verified drivers and show labels only when backed by the corresponding API data. Replace “Live”/“Live now” with lifecycle wording and strip vehicle colour from app-generated data.
- Vehicle and Profile: hide Delete account, unsupported vehicle settings and notification toggles. Use saved address labels and keep theme choice client-side. Hide the SOS affordance.
- Location: use the native keyboard, actionable permissions and Google attribution with standalone Places predictions. Mock pickup addresses, results, maps and route distances must be replaced with real data.
- Notifications: omit department embellishments. Map driver-document and cancellation icons only for recognized events.
- Home: confirm the Filters sheet and available fields against the documented nearby query before exposing controls. Route distance and duration come from Google. Use a straight line on route failure.
- System error: remove the blanket “Your booked seats are safe” claim. Use a retry action and concise failure copy.

## C. Contract checks

| Topic | Verified contract and implementation implications |
|---|---|
| Signup password, name and phone | `POST /auth/signup` requires `full_name` (2–100), `email`, `phone`, `password` and `confirm_password`. Combine Stitch’s first and last names for `full_name`. F04b shows a Mobile number field as an approved deviation until T23. Both password fields have a minimum length of 8. Uppercase, digit and symbol rules are unspecified. Keep sign-in email/password only. |
| Email OTP and recovery | Authenticated `POST /auth/send-email-otp` and `POST /auth/verify-email-otp` use `email`, with a six-character `code` for verification. Resend documents HTTP 429 for budget/limit exhaustion. The shared auth-limit response documents `Retry-After`. Email OTP expires after 10 minutes. The OTP-specific cooldown, attempt cap and distinct wrong/expired/locked error codes are unspecified. Recovery is `POST /auth/recovery/request` with email, followed by `POST /auth/recovery/confirm` with email, six-character code, password and confirmation (8–72 characters). Invalid and expired recovery codes share HTTP 400. |
| Routes, Places and map status | `GoogleMapsLocationService` already uses direct HTTP to legacy Directions and decodes overview polylines. Home and the Offer form call it. Distance Matrix has its own cache. A shared per-pair polyline cache with straight-line fallback is still required. Billing/API enablement is operator-confirmed. Cloud key restrictions were not verified in F00. F07 replaces legacy Places search (which fetches details for each prediction) with the prescribed Autocomplete (New) flow. Nearby provides `heading_deg`, `distance_m`, `my_role` and a fixed `is_live: false`. Use real pickups and lifecycle status where available. |
| Campus places | Stitch shows multiple campus pickup rows. `GET /places/campus` returns one configured point or HTTP 404 when campus is unconfigured. Render only the configured point and keep saved places and recent points available. |
| One-off ride price and seats | `POST /ride/create` (also `POST /rides`) accepts optional nullable numeric `price` with no documented numeric limits, currency field or suggestion. Driver enters INR per seat. `passenger_count` is 1–8. Keep create/join gates driven by documented errors. |
| Account actions and preferences | `POST /auth/logout` and `POST /auth/logout-all` exist. Account deletion, the three notification toggles and a reminder lead-time preference are undocumented. Push device registration and notification-read APIs are distinct from preferences. The auth data source also has a legacy `POST /fcm/token` call. The documented operations are `POST /push/register` and `POST /push/unregister`. Hide these controls until supported. |
| Recurring ride creation and management | Repeat uses the existing `SubscriptionService.createSubscription` call to `POST /subscription/create`, including `recurring_days` and `start_date`. That path and list paths appear in OpenAPI metadata without operation schemas. Detail and chat operations are described. Subscribe/unsubscribe and subscription edit/delete are existing client calls without operation schemas. Preserve working behaviour and request the complete contract before changing payloads. The one-off ride contract documents join/leave/start/complete. Generic ride edit/cancel and passenger-management operations are unspecified. |
| Chats | Ride chat is participant-only and group-based. History and send include sender details with nullable avatar. Mark-read updates the caller’s state. Per-recipient delivery/read receipts are undocumented, so hide the double tick. Use `can-send` for a read-only thread when access is retained. Render expiry/access states from the API. |
| Ride detail and history | No standalone one-off ride detail or passenger-roster operation is documented. Nearby offers `has_passengers` and seat counts with no before/after-join name or avatar schema. Progress is for the driver or active participant. The verification summary is limited to active passengers on scheduled/started rides and returns `verified`, optional model and optional `masked_plate` matching `****0123`. History exposes id, locations, departure and status with role/status filters and a cursor. It does not guarantee price or seats. Render fields only when available, and keep subscription cards in Recurring rides. |
| Notifications | Group unread chat with `group_chat=true`. Use server `deep_link` when present and routeable. Mark displayed grouped IDs with the read endpoint as appropriate. Suppress age when `timestamp_unknown` is true. No dismissal endpoint is documented. Send to the app’s confirmed routes or fall back to the inbox. |
| Driver and vehicle settings | Upload URL and submit exist. Submit accepts document numbers and an existing vehicle ID or new vehicle model/plate, with no DOB or holder-name fields. `GET /driver/status` returns aggregate status only. Per-document status, expiry, rejection reason, vehicle listing and standalone vehicle setting writes are undocumented. F14 requires these response details and backend rollout confirmation. Keep the plate-change re-verification warning when that flow is supported. |
| Avatar | Upload URL accepts JPEG, PNG or WebP up to 2 MiB. Crop square and compress under 2 MB per spec, upload with the presigned instructions, then confirm. Remove via `DELETE /me/avatar`. Use initials for null avatars. |

## D. Screens still missing in Stitch (MISSING)
- Ride detail variants: not joined (Join ride + confirm), driver's own view (manage/cancel), ride full, completed, cancelled, in progress. (Stitch has only the passenger-joined view and the "Leave this ride?" dialog.)
- Create ride step 1 (route) and the "driver not verified" blocking card on Create ride.
- Driver verification entry form per document (number, DOB for licence, holder name), capture/gallery with quality hints, upload progress, "not submitted" state.
- Photo step details: crop/preview, upload progress, too large / wrong type errors, camera and library permission states. Avatar change/remove sheet.
- OTP states: success, expired, too many attempts. Sign-in error states.
- Chat: group header (route, time, participant avatars), sender names on incoming bubbles, empty thread, sending/failed/retry, read-only expired-chat banner.
- Location search: loading, no results, error, offline, and a "Use current location" row.
- Log out of all devices, session-expired screen and pre-permission explainer for notifications. A delete-account confirmation depends on backend support.
- Subscriptions: list (offered / joined), subscription detail (route, days, time, price per seat, subscribers), join/leave confirm, and the subscription chat room (use the chat thread pattern with a "Repeats" header chip). Not in Stitch yet; follow the tokens and `design-spec.md`.
- Vehicle list if multiple vehicles are approved.
- Location map picker, ride history status filter, review/success for Create, and Profile saved-place editor. Use the design-spec fallback for these flows.

## E. Decisions
**Decided by the operator**
1. Subscriptions stay: a repeating event with its own dedicated chat room (already implemented). Placement default: Profile -> Recurring rides, plus their chats in the Chats tab with a "Repeats" chip. The operator can change the placement later.
2. Route lines are required; the API and billing are in place.
3. Vehicle colour is removed everywhere.
4. Price per seat is entered by the driver only; no "fair split" badge.

**Still open (safe defaults applied; the agent does not stop for these)**
- Ratings and departments: hidden everywhere until the backend supports them.
- Support contact ("Contact campus transport desk"): hidden.
- Offline ride cache: not built; offline copy says "You are offline. Reconnect to book or message."
- Optional backend improvement: store the route polyline, distance and duration on the ride at creation so passengers do not each call the Routes API (see ui-tasks Open questions).

**DECIDE before implementing the affected behaviour**
- Auth (F04): follow the operator answers. OTP uses generic 400 feedback and a 30-second local backoff only on 429 when the server omits Retry-After.
- Rides and subscriptions (F08/F09/F16): supply the missing recurring operations and decide permitted one-off management actions and what passenger details each role can see.
- Account settings (F13): decide whether to add account deletion, notification preferences, vehicle settings and multi-vehicle support.
- Driver verification (F14): confirm rollout and the per-document read contract.
- Notifications and chat (F11/F12): confirm any server dismissal or receipt behaviour before adding these controls. Hide until supported.

## F. Translation notes
- Tokens: no `DESIGN.md`. Use the `tailwind-config` block in any `screen.html` (identical across screens): light and dark colour roles, radii (8/12/16/24), spacing (4-48), type scale, motion (100/180/280/320 ms).
- Fonts: Plus Jakarta Sans (display/headline/title), Instrument Sans (body/label/caption), Source Code Pro (plates, OTP digits). Bundle as assets.
- Icons: Material Symbols Rounded -> Flutter `Icons.*_rounded`.
- Frames are 390 px wide with `min-h-[884px]`: no hard-coded heights; every screen scrolls on short screens (360x640).
- Smallest text is 11 px (`caption`); use it for timestamps only and respect dynamic type.
- Location search: when Places Autocomplete predictions are shown without a Google map, Google's attribution ("Powered by Google") must be displayed.
- Stitch shows OTP error with colour + icon + text (good); keep all status information non-colour-only.
- The formatter uses elapsed minutes/hours for the first 24 hours, even across local midnight. It uses Yesterday for the previous local calendar date after that period.
- Dark mode: use the explicit dark palette and per-component `dark:` classes. The export includes one screenshot per screen and no dedicated dark references. Reuse light layout and typography. Assume dark variants for inferred controls and verify contrast and maps in F01/F15. The current app selects light mode.
- F04a uses a locally generated illustration of an unlabelled campus gate, two supported trust cards, and the Stitch footer. Sign-in omits the unsupported phone OTP action.
- Home car markers and their pulse are absent from the exports. Use F29's top-down dark cars with a white outline and a primary ring on selection. Keep the route pins distinct.
