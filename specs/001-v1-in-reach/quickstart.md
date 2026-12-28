# Quickstart: validating v1: in reach

How to prove the feature works end to end. Commands for scripts and targets that don't
exist yet are the planned names from the [plan](plan.md#project-structure); the
[verification table](plan.md#verification-mandatory) maps each requirement to these
scenarios.

## Prerequisites

- A notched MacBook on macOS 27 (record the build: `sw_vers`), Apple silicon.
- Xcode 27.3, XcodeGen, rustup (installs the toolchain in `rust-toolchain.toml`), Node
  from `.node-version`.
- A Developer ID signing identity on the Mac, so the Accessibility grant survives
  rebuilds.
- For display scenarios: an external display.

## Safety rules for every on-Mac scenario

The menu bar is the maintainer's live bar (AGENTS.md, "Working on the maintainer's
Mac").

1. Before: snapshot the bar's order and hidden set with
   `beret-diagnostics snapshot > /tmp/before.txt` (a development tool that writes the
   order locally and never into the repository).
2. Use `BeretTestItems.app` items; touching another app's item needs the maintainer's
   go-ahead for that run.
3. Don't touch the mouse or keyboard while beret moves items.
4. After: snapshot again and `diff` with the first; restore any difference.

## Build and automated checks

```sh
npm ci --ignore-scripts --no-fund --no-audit && npm run lint:markdown
bash scripts/check-rust.sh          # fmt, clippy -D warnings, cargo test (core, store)
bash scripts/build-beretkit.sh      # UniFFI bindings + BeretFFI.xcframework
bash scripts/test-beretkit.sh       # BeretKit tests
xcodegen --spec apple/project.yml
xcodebuild test -project apple/beret.xcodeproj -scheme beret -destination 'platform=macOS'
```

Expected: all pass; the app tests run on anonymised fixtures and never touch the live
bar.

## Scenario 1: first run (US1-1)

Run `bash scripts/run-beret.sh --reset` (it keeps one registered copy in
`~/Applications` and clears beret's Accessibility record). Expected: the explanation
appears with a button that opens Privacy & Security › Accessibility with beret listed;
the bar is unchanged (snapshots identical). Switch beret on: without relaunching, the
hotkey setup appears and the log shows `Self-check passed`. Switch it off again: the log
says every icon is back and the explanation returns. Development builds keep settings in
memory only (D4), so they ask for the hotkey on every launch until kafkade-core's
encrypted storage exists; that isn't a bug.

### Troubleshooting first run on macOS 27.3

- On 27.3, an app without the assistive-technology entitlement is asked for **System &
  App Protection Override** rather than Accessibility (spike #31). Review the warning and
  allow it for development; revoke it in the same pane afterwards.
- If the button opens Settings but beret isn't listed and no prompt appears, macOS has
  put beret on its "recently denied" list (log: `universalAccessAuthWarn` …
  `phase=recentlyDenied`), which silently drops beret's requests. Clear it from a
  terminal that has Full Disk Access (switch that off again afterwards), then relaunch
  beret:

  ```sh
  defaults delete com.apple.universalaccess axAuthWarnRecentlyDeniedApplications
  osascript -e 'quit app "beret"'; open ~/Applications/beret.app
  ```

- If beret isn't listed after its permission was reset (for example by `tccutil`), quit
  and relaunch it so it asks again, or add `~/Applications/beret.app` with the pane's +
  button.
- Avoid running `run-beret.sh --reset` repeatedly: clearing beret's record can put it
  straight back on the "recently denied" list.

## Scenario 2: reach everything from the panel (US1)

Launch `BeretTestItems.app --args --items 6 --popover` so some items overflow. Keep
typing in another app (TextEdit) and press the hotkey. Expected: the panel opens below
the notch within 100 ms (signpost `panel.open`), TextEdit stays the active app, the
panel lists the overflowed test items marked "overflowed", items of one app
distinguishable. Activate each with the mouse and with ↓ + Return. Expected: its menu or
popover opens within 200 ms, measured from beret's `Item chosen in the panel.` line
(logged as the choice is made, before the panel closes) to the test app's `menu opened`
/ `popover opened` line, both read from one `log stream --level debug --style compact
--predicate 'subsystem BEGINSWITH "com.kafkade.beret"'` so the timestamps share a clock.
The signposts `item.activate` (choice to Accessibility call returning) and
`item.activate.ax` (the call alone) are for Instruments. `beret-diagnostics pointer-trace` shows
zero pointer movement. Esc, the hotkey and an outside click each close the panel, and
typing goes back to TextEdit. ⌥Return on an item without a native secondary menu shows
the opt-in note and moves nothing. Repeat with VoiceOver on.

`bash scripts/test-ui.sh` automates the keyboard part (every overflowed test item, no
pointer movement, Esc) and the Settings window; latency, the mouse, an outside click and
VoiceOver stay manual.

## Scenario 3: choose and order (US2)

Open Edit Layout. Expected: every item in bar order; Clock and Control Center marked
fixed with the Settings link. Move one item of the multi-item test app to Hidden, swap
the order of two of its items, Apply. Expected: the notice appears first; the pointer
moves only during the apply and returns; the bar matches the editor. Make Shown too wide:
the fit warning names the overflowing items. Quit and relaunch the test app, then beret:
the bar still matches, and nothing moved the pointer. With the camera on: its indicator
stays visible throughout.

## Scenario 4: never break the bar (US3)

With test items hidden and reordered:

| Fault | Command | Expected |
| --- | --- | --- |
| Undo | beret menu › Undo Last Change | Bar returns to the previous layout |
| Reset | beret menu › Reset to macOS Default | Every item shown, original order restored |
| Quit | `osascript -e 'quit app "beret"'` | Every hidden item back within 1 s |
| Crash | `kill -9 $(pgrep -x beret)` | Same, no relaunch |
| Crash mid-move | Start an Apply, then `kill -9` beret, and separately `kill -9 $(pgrep -x beret-mover)` | No button or modifier held (`beret-diagnostics input-state`), pointer usable |
| Permission lost | Turn beret off in Settings › Privacy & Security › Accessibility | Every item back; notice once |
| Unexpected tree | Launch with `BERET_SELFCHECK_FAULT=1` (development builds only) | Safe mode: nothing hidden or moved, one notice |
| Mis-grab | Apply while `BeretTestItems.app` reshuffles its items | Batch aborts, bar usable, notice says what was done |

After each: `defaults export com.apple.MenuBarAgent -` compared with the export taken
before; only analytics counters may differ.

## Scenario 5: everywhere, all day (US4)

Connect an external display: the panel opens below its menu bar. Disconnect while beret
runs: the next panel uses the built-in display's geometry. Turn on launch at login, log
out and in: beret starts and items stay hidden with no pointer movement. Idle for an
hour: `top -l 0 -stats pid,cpu,idlew -pid $(pgrep -x beret)` averages about 0 % CPU and
0 idle wake-ups; typing and scrolling feel no different from a baseline with beret quit
(measured in #27).

## Scenario 6: upgrade (P0-8)

Follow the spike report's "Upgrade test plan" with a saved layout, on the next point
release and the current beta, recording each build (#28).
