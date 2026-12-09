# docs/design-spec.md — MRIDE UI/UX spec (for implementation)

> **Precedence:** the Stitch export in `docs/design/` is the visual source of truth. This spec defines behaviour, states, data rules and the fallback design for any screen Stitch does not cover. Where Stitch and this spec disagree on layout, colour or component style, follow Stitch; on data, security, or flows, follow this spec and the backend contract. Log conflicts in `docs/design/gaps.md`.

## Principles
Map-first, minimal, trustworthy. One primary action per screen. Real data only. Calm, professional tone (faculty audience, 25-60).

## Tokens (take exact values from `docs/design/DESIGN.md`; the notes below are fallback only; define in `lib/shared/themes`, light + dark)
- Primary: blue near `#2563EB`; deep navy for text; neutral greys for surfaces. Semantic: success, warning, error. Provide exact hex values for both themes and check WCAG AA contrast.
- Typography: keep the current font family unless F01 changes it. Scale: display, title, body, label, caption (sizes, weights, line heights in the theme).
- Spacing: 8pt grid. Radii: 12 (inputs/cards), 16-24 (sheets). Soft elevation, no heavy borders on every field.
- Motion: sheet snap points, 200-300ms transitions, respect reduced motion.

## Navigation
Default: bottom navigation with 4 tabs: **Home, Rides, Chats, Profile**. If the Stitch screens specify a different pattern, follow Stitch. Notifications live behind a bell icon with an unread badge in the app bar. Replace the hamburger drawer (History/Inbox/Subscriptions/Chat/Settings were overlapping). Subscriptions (recurring rides, each with a dedicated chat room) are reachable from Profile -> Recurring rides, and their chats appear in the Chats tab with a "Repeats" chip. Restyle the existing subscriptions feature with the same tokens and components.

## Screens

**Auth**
- Landing: simple, one clear Sign in / Sign up. Fix the footer typo "Sabysasachi".
- Sign in: email + password only (no phone field). Inline error mapping for `email_domain_not_allowed`, wrong credentials, `429`.
- Sign up: first name, last name, institute email (inline hint `name@mriu.edu.in`, validated client-side as UX only), password with visible rules, confirm. Decorative illustration must never overlap inputs.
- OTP screen: 6 boxes, resend with countdown, clear error states.
- Photo step (after OTP success): "Add a photo" with Skip. Crop square, compress to < 2 MB before upload. No photo -> initials avatar.

**Home (map-first)**
- Segmented control Offer | Request. One pickup/destination card (single source of truth; prefilled pickup from GPS shown as editable, not greyed).
- Nearby rides as cards in a draggable bottom sheet AND as small car markers at each ride's pickup point, rotated by `heading_deg`, with a subtle idle pulse and a time chip. Tapping a marker highlights its card; swiping cards pans the map. Only real rides from the API. User's own rides are pinned first with a role chip (Driver / Passenger).
- Empty state: "No rides nearby right now" with a primary "Offer a ride" action.

**Location search**
Full-screen page (never inside the bottom sheet, so the keyboard cannot cover results). Two fields pinned at top; results list is the only scroller. Before typing: Saved places, Recent, Campus points, and "Choose on map". Places Autocomplete (New) with session tokens, ~200ms debounce, cancel stale requests, ignore out-of-order responses, bias to Faridabad/NCR, show local results instantly and merge network results. Fetch place details only on selection.

**Create ride (Offer)**
Progressive form: route (map preview with the route line, distance and duration) -> date & time -> Repeat (days) -> seats & price per seat -> vehicle (make/model, plate) -> review -> Create. The driver sets the price per seat; show it with the INR symbol (no fair-split badge). If Repeat is on, the ride is created as a subscription (recurring event with its own chat room) using the existing subscription flow. If the API returns `403 driver_not_verified`, show a clear card explaining verification is required, with a button to the driver-verification flow (when it exists).

**Ride detail**
Route map, status chip (Scheduled / In progress / Completed / Cancelled / Expired), driver with avatar, passengers with avatars, vehicle model and masked plate, a verified label ONLY when `verified` is true, chat shortcut, Join / Leave / Cancel actions with confirm dialogs.

**Rides tab**
Segmented: Created | Joined | History. History uses `/rides/history` with cursor pagination and status filter. Rich ride cards (route, time, price, status chip). Empty states have a next action.

**Chats**
List rows: counterpart avatar and name, route, ride date, role, status chip, last message, unread badge. Expired chats are labelled clearly ("Ride ended"). Thread: message bubbles, timestamps, quick replies ("On my way", "Running 5 min late").

**Notifications**
Grouped Today / Earlier. Typed icons and colours (message, passenger joined, passenger left, reminder, cancelled). Group repeated chat messages ("3 new messages in ride #15"). Tap opens the target (deep link). Swipe to dismiss, and a single "Mark all read".

**Profile / Settings**
Avatar with change/remove, one Edit mode for name/phone/email fields, saved places (addresses, not coordinates), theme switch, driver verification entry, Logout and "Log out of all devices". Never display raw latitude/longitude.

**Driver verification (later, after backend tasks)**
Stepper: Licence -> Registration (RC) -> Insurance, camera/gallery capture with quality hints, upload, status per document (Submitted / Under review / Approved / Rejected with reason / Expired). Label honestly: "Submitted" is not "Verified".

## Cross-cutting
- Time display (matches Stitch): under 1 hour "12m", under 24 hours "5h", yesterday "Yesterday", otherwise a date ("Oct 28", with the year if it is not the current year). Never weeks. Licence plates use the mono font.
- Currency: INR symbol, no decimals unless needed.
- Microcopy: short, polite, specific. Permission prompts explain WHY before the OS dialog (location, notifications).
- Accessibility: semantics labels, dynamic type does not break layouts, status never colour-only.