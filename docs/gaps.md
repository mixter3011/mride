# docs/design/gaps.md — Stitch vs product reality (pre-seeded; the agent extends it)

Status key: **FIX** = change when implementing (do not copy from Stitch) · **HIDE** = do not build until the backend/product supports it · **DECIDE** = needs the operator's decision (stop and ask) · **MISSING** = no Stitch screen yet (use `docs/design-spec.md` as fallback)

## A. Factual corrections (FIX)
| Where | Stitch shows | Use instead |
|---|---|---|
| `signin`, `profile_settings` | `...@mriirs.edu.in` (the later screens already use `mriu.edu.in`) | The institute domain is `mriu.edu.in`. Never hard-code it in widgets; the hint comes from config |
| Landing, System states (empty) | Hotlinked remote illustration with a gate sign reading "CITY UNIVERSITY" | Bundle a local asset with neutral text. Never load design-time image URLs at runtime (all `lh3.googleusercontent.com` images are placeholders, including the avatars) |
| Landing trust chips | "Campus ID", "SOS & Share" | Claims the app supports: "Verified faculty email", "Fair cost split", "Chat with co-travellers" |
| Notification times | "2m", "1h", "Yesterday", "Oct 28" | Keep. Formatter: < 1 h "12m", < 24 h "5h", yesterday "Yesterday", else date (year if not current). Never weeks |
| Sign up footer | "Already verified? Sign in" | "Already have an account? Sign in" |
| Sign up | No Terms of Service / Privacy Policy consent (the old app had it) | Keep a consent checkbox with links (app-store and data-protection requirement) |
| Forgot / reset password | "Forgot | Reset" shown as freely switchable tabs; the Reset step has new-password fields but NO code field | Build as a linear two-step flow: email -> (code + new password + confirm). The reset step must include the 6-digit code input, or route through the OTP screen. Confirm the exact flow in the contract |
| Vehicle helper text | "Only the last 4 digits are shown to passengers" | Use the backend's masked plate format verbatim (for example `HR 51 *** 4821`). Never compute the mask on the client; fix the copy to "Passengers see a masked plate" |
| Driver verification | Full licence number shown ("DL-HR51-2019004812") | Show only what `GET /driver/status` returns (status, masked number if provided, expiry date). Never display or store a raw document number |
| Driver verification | "Usually verified within 24 hours" | Do not promise a review time. Use "We will notify you when it is reviewed" |
| Driver verification | "Required before offering rides" | True only when `REQUIRE_DRIVER_VERIFICATION` is on. Use neutral copy ("Verify your vehicle documents") unless the API tells the app the gate is active |
| Ride detail | Chip "RC verified" | Use "Verified driver" bound to the contract's `verified` flag. Never claim a verification the API did not report |

## B. Features shown that are unsupported or out of scope (HIDE)
| Where | Element | Reason |
|---|---|---|
| Sign in | "Sign in with phone OTP" and the OR divider | Login is email + password only |
| My Rides | "Open live trip" | Live tracking is deferred. Show "View ride" |
| Profile | "Privacy & SOS contacts" | No SOS backend. Rename "Privacy" or hide |
| Landing | "SOS & Share" chip | See A |
| Home, Chats, Ride detail, Profile | Driver "4.9 ★" ratings | No rating system. Show only if the contract returns a real `rating` |
| Home, Ride detail, Profile, Edit profile | Department ("CSE", "Mechanical Dept", Department field) | No department on the user model today (see E4). Hide until it exists |
| Vehicle form, ride cards, profile, ride detail, chat samples | "Colour" field and "(Silver)" suffixes | DECIDED: colour is removed. Show make/model (name) and plate only |
| Driver verification | "Faculty ID card: Submitted" row | Only three documents exist: licence, RC, insurance |
| Driver verification | "Contact campus transport desk" button | Hidden by default (no real contact exists). Show only if the operator supplies one (E3) |
| System states (offline) | "Showing your saved rides" | The app does not cache rides for offline use. Use "You are offline. Reconnect to book or message" unless a ride cache is built |

## C. Needs a contract check (F00 verifies against `docs/backend/openapi.yaml`)
- Password rules shown at sign-up (8+ characters, 1 uppercase, 1 number, optional symbol) must match the backend's actual validation.
- OTP length (6), resend limits, attempt limits (error states: wrong, expired, too many attempts), and the forgot/reset flow including the code field.
- Route lines, distance and duration: DECIDED, required (API and billing already enabled). F00 checks how the app already calls Google (for example `GoogleMapsLocationService`) and the key restrictions, and reuses that path. Calls must be cached per origin/destination pair and never made on pan.
- Price: DECIDED, price per seat set by the driver. F00 checks the ride contract for the price field and any server-side limits.
- "Delete account", "Log out of all devices" (`/auth/logout-all` exists), "Notification preferences" (three toggles: ride joins and cancellations, chat messages, departure reminders; the reminder lead time "30 minutes" must come from the API or config, not be hard-coded).
- Subscriptions: DECIDED, kept as recurring rides with a dedicated chat room. F00 maps the existing subscription endpoints and `features/subscriptions` code to the new screens and confirms what "Repeat" on Create ride calls (create subscription vs create ride). "Manage ride" meaning (edit, cancel, passengers).
- Chat: read receipts (double tick) semantics for group rides; the ride chat is a group chat.
- Ride detail: which passenger fields the API returns before and after joining (names, avatars).

## D. Screens still missing in Stitch (MISSING)
- Ride detail variants: not joined (Join ride + confirm), driver's own view (manage/cancel), ride full, completed, cancelled, in progress. (Stitch has only the passenger-joined view and the "Leave this ride?" dialog.)
- Create ride step 1 (route) and the "driver not verified" blocking card on Create ride.
- Driver verification entry form per document (number, DOB for licence, holder name), capture/gallery with quality hints, upload progress, "not submitted" state.
- Photo step details: crop/preview, upload progress, too large / wrong type errors, camera and library permission states. Avatar change/remove sheet.
- OTP states: success, expired, too many attempts. Sign-in error states.
- Chat: group header (route, time, participant avatars), sender names on incoming bubbles, empty thread, sending/failed/retry, read-only expired-chat banner.
- Location search: loading, no results, error, offline, and a "Use current location" row.
- Log out of all devices, delete-account confirm, session-expired screen, pre-permission explainer for notifications.
- Subscriptions: list (offered / joined), subscription detail (route, days, time, price per seat, subscribers), join/leave confirm, and the subscription chat room (use the chat thread pattern with a "Repeats" header chip). Not in Stitch yet; follow the tokens and `design-spec.md`.
- Vehicle list (if more than one vehicle is allowed).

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

## F. Translation notes
- Tokens: no `DESIGN.md`. Use the `tailwind-config` block in any `screen.html` (identical across screens): light and dark colour roles, radii (8/12/16/24), spacing (4-48), type scale, motion (100/180/280/320 ms).
- Fonts: Plus Jakarta Sans (display/headline/title), Instrument Sans (body/label/caption), Source Code Pro (plates, OTP digits). Bundle as assets.
- Icons: Material Symbols Rounded -> Flutter `Icons.*_rounded`.
- Frames are 390 px wide with `min-h-[884px]`: no hard-coded heights; every screen scrolls on short screens (360x640).
- Smallest text is 11 px (`caption`); use it for timestamps only and respect dynamic type.
- Location search: when Places Autocomplete predictions are shown without a Google map, Google's attribution ("Powered by Google") must be displayed.
- Stitch shows OTP error with colour + icon + text (good); keep all status information non-colour-only.
- Dark mode: tokens exist, no dark screenshots; compare visually.
- Car markers on the Home map and unread dot styles are not in Stitch; follow `docs/design-spec.md`.