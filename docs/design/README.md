# docs/design/ — Stitch design handoff

Visual source of truth for the app. Exported from Google Stitch; do not edit the exported files by hand (re-export instead).

## Layout
```
docs/design/
  (no DESIGN.md exported: tokens come from the tailwind-config block inside any screens/*/screen.html)
  screens/
    01-landing/        screen.html  screen.png
    02-sign-in/        screen.html  screen.png
    03-sign-up/ ...
  screen-map.md        # written by the agent in F00: Stitch screen -> app screen, route, task, endpoints
  token-map.md         # written by the agent in F00: DESIGN.md tokens -> shad_theme.dart
  gaps.md              # elements Stitch has that the backend/app cannot support, conflicts, assumptions
```

## How to export from Stitch (operator)
1. Open the Stitch project, select all the finished screens, and download their HTML and images (a zip). Also export the project's `DESIGN.md`.
2. Unzip into `docs/design/screens/<NN-name>/` (one folder per screen with `screen.html` and `screen.png`). If Stitch also gives you a `DESIGN.md`, put it at `docs/design/DESIGN.md`; otherwise tokens come from the `tailwind-config` block in the HTML.
3. Current files: `landing`, `signin`, `home_request`, `home_create_ride`, `my_rides`, `chats`, `notifications`, `profile_settings` (each `.html` + `.png`). Put each pair in `screens/<name>/screen.html` and `screens/<name>/screen.png`. `gaps.md` and `screen-map.md` are already pre-seeded; F00 verifies and extends them.
4. If a screen only exists as an image, include the `.png` alone. HTML plus `DESIGN.md` is the most reliable reference; attach the PNG in the session too when your Codex version supports image input.

## Rules for using the designs
See "Design source of truth" in `AGENTS.md`. In short: match the visuals, take behaviour and data from the contract, never embed HTML, never ship placeholder content, never fake data for elements the backend does not support (log them in `gaps.md`).

## Re-exporting
When the designs change in Stitch, re-export the affected screens over the old ones, then ask the agent to update `screen-map.md`, `token-map.md` and `gaps.md` and to list which implemented screens now differ.