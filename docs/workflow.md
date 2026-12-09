# docs/workflow.md — how to approach every UI task

## 1. Start of session
1. Read `AGENTS.md`, this file, `docs/design-spec.md`, `docs/design/README.md`.
2. From `docs/ui-tasks.md` read ONLY the task table, Open questions, and the latest 3 handoff notes.
3. Work on the task(s) named in the prompt. If none is named, take the first `[ ]` task whose dependencies are `[x]`.
4. If `docs/frontend-architecture.md`, `docs/design/screen-map.md` or `docs/design/token-map.md` exist, read them.
5. Restate the task in 2-3 lines with its acceptance criteria. Then proceed.

## 2. Resume protocol (previous session was cut off)
Run `git status --short`, `git log --oneline -n 30`, `git tag --list 'pre-F*'`, `git stash list`. Commit work that analyzes and tests clean as `F<id>: <summary>`; commit incomplete-but-compiling work as `F<id>: WIP` and mark `[~]` with what remains; stash anything that does not compile (`git stash push -u -m "F<id> wip"`, never discard). Update `docs/ui-tasks.md` to match reality before continuing.

## 3. The loop
1. **Locate** the screens, cubits, repositories and routes involved (targeted search).
2. **Open the design reference** for the screen in `docs/design/screens/<name>/` (`screen.html`, and `screen.png` if you can view images) and the relevant `DESIGN.md` sections. Note the layout, spacing, type, colours and states you must match.
3. **Check the contract** in `docs/backend/openapi.yaml` for every endpoint you call (exact request and response shape).
4. **Plan** in <= 10 lines: files, cubit states, routes, tests, any gaps.
5. **Implement**: models/data -> cubit/state -> widgets (using shared components and theme tokens) -> routing.
6. **Test**: unit tests for cubits, formatters and parsers; widget tests for loading, empty, error and populated states. Mock the network.
7. **Verify**: `dart format .`, `flutter analyze` (no new warnings), `flutter test`.
8. **Parity check**: compare against the Stitch reference for layout, spacing, type, colour, icons, and states. List deviations and the reason in the handoff note; log design gaps in `docs/design/gaps.md`.
9. **Hand over a simulator checklist**: exact steps the user should follow (screen, taps, what to see in light and dark mode).
10. **Checkpoint after EVERY subtask**: commit `F<id>: <summary>`, update that row in `docs/ui-tasks.md`, add a 3-line handoff note. Never stop with uncommitted work; if you are running low on budget, checkpoint and stop.

## 4. Batch mode
When the prompt lists several tasks: do them in order, one commit and one `pre-F<id>` tag each, full verify after each. Stop at the first failure you cannot fix and record it; do not skip ahead.

## 5. Definition of done
- Acceptance criteria met; `flutter analyze` clean for touched files; `flutter test` passes.
- Loading, empty, error and offline states exist for the screens touched.
- Light and dark themes work. No hard-coded colours, sizes or fonts.
- Visual parity with the Stitch reference, or deviations are listed.
- The backend contract was followed; mismatches are recorded as Open questions.
- A simulator checklist is in the handoff note.

## 6. Quota and size
- Split any task that touches more than ~10 files (e.g. F06a, F06b) and do only the first.
- Do not paste whole files in replies. Summarise and show only the relevant diff.
- Do not read all of `docs/design/screens/`; open only the screens for the current task.

## 7. When blocked
Missing endpoint, unclear design, or a secret: stop, write the exact question under "Open questions", mark the task `[!]`. Never fake a backend response in production code to make a screen look finished.
