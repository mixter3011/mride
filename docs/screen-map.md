# docs/design/screen-map.md — Stitch screens -> app (pre-seeded; the agent fills endpoints and routes in F00)

| Stitch file | App screen | Task | Notes |
|---|---|---|---|
| landing | Landing | F04 | Fix chips and image (gaps A/B) |
| signin | Sign in | F04 | Email + password only; hide phone OTP; fix domain |
| 09_sign_up | Sign up | F04 | Add consent checkbox; fix footer copy; password rules must match backend |
| 10_otp_verification | OTP verification | F04 | Wrong/expired/locked states; resend countdown from Retry-After |
| 11_add_photo | Photo step (optional) | F05 | Add crop, progress, error and permission states |
| 12_forgot_reset_password | Forgot / reset password | F04 | Linear 2-step flow; reset needs the code field |
| home_request | Home, Request mode | F06 | Add car markers and idle pulse; route line per E2 |
| home_create_ride | Create ride sheet | F08 | Build "step 1" from design-spec; handle `driver_not_verified` |
| 13_location_search | Location search | F07 | Add Google attribution, "Use current location", loading/empty/error states |
| 14_ride_detail | Ride detail (passenger, joined) | F09 | Build the other variants; "Leave this ride?" dialog is in the HTML |
| my_rides | Rides tab | F10 | Replace "Open live trip" with "View ride" |
| chats | Chats list | F11 | |
| 15_chat_thread | Chat thread | F11 | Group header, sender names, send states, expired banner |
| notifications | Notifications | F12 | Add icons for ride cancelled and driver status |
| profile_settings | Profile | F13 | Fix domain; add avatar change, driver verification row, log out of all devices |
| 17_vehicle_profile_notifications | Account settings (Vehicle / Edit profile / Notifications) | F13 | Hide Colour/Department until supported; masked-plate copy; plate change needs re-verification |
| 16_driver_verification | Driver verification | F14 | Blocked on backend; fix copy; add entry form |
| (none) | Subscriptions: list, detail, join, subscription chat | F16 | MISSING in Stitch; reuse `features/subscriptions` and the chat thread pattern |
| 18_empty_error_offline_states | Shared empty/error/offline/permission components | F01, F15 | Fix image; offline copy |

Shell: bottom navigation Home, My Rides, Chats, Profile, with a notification bell (badge) in the top bar.