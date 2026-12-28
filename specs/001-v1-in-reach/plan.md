# Implementation Plan: v1: in reach

**Branch**: none (Spec Kit's Git extension isn't installed; the maintainer creates branches) | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-v1-in-reach/spec.md`, accepted
2026-12-26 with D1–D4 as recommended.

**Status**: Accepted

## Summary

beret v1 is a macOS 27 menu bar agent that keeps chosen icons in reach on a notched Mac:
a panel beneath the notch that opens any icon that isn't visible without moving the
pointer, Shown and Hidden sections edited in a layout editor and applied in one batch,
and undo, reset, and recovery that give every icon back on any failure.

The approach is the mechanism measured in Phase 0 on macOS 27.3
([ADR 0001](../../docs/adr/0001-menu-bar-mechanism.md)): read MenuBarAgent's
Accessibility tree, hide with beret's own divider item, move with a hit-tested Cmd-drag
in a crash-safe helper, activate with `AXPress`. It sits behind one `ItemController`
boundary. A small Rust core plans moves and matches identities
([ADR 0002](../../docs/adr/0002-rust-core-boundary.md)). Saved data is encrypted through
kafkade-core; until kafkade-core provides keys, development builds save nothing to disk
(D4, [research R14](research.md#r14-encrypted-storage-before-kafkade-cores-encrypted-storage-d4)).

## Technical Context

**Language/Version**: Swift 6.4 (Swift 6 language mode) with Xcode 27.3; Rust 1.100.1,
edition 2024 ([R1](research.md#r1-toolchains))

**Primary Dependencies**: AppKit and SwiftUI; ApplicationServices (Accessibility,
CGEvent); Carbon `RegisterEventHotKey`; ServiceManagement; UniFFI 0.33.0; kafkade-store
v0.1.0 and, when released, kafkade-core's keychain package; `proptest` (dev). No
third-party runtime SDKs.

**Storage**: SQLCipher database through `beret-store` on kafkade-store, only with a key
from kafkade-core; in memory until then ([R14](research.md#r14-encrypted-storage-before-kafkade-cores-encrypted-storage-d4),
[data model](data-model.md#storage-schema-version-1-beret-store))

**Testing**: `cargo test` with `proptest`; Swift Testing for `BeretKit` and the app's
unit tests on anonymised AX fixtures; on-Mac procedures in [quickstart.md](quickstart.md)
with `BeretTestItems.app` and `beret-diagnostics` ([R15](research.md#r15-testing-strategy))

**Target Platform**: macOS 27.0 and later, Apple silicon (`arm64`) only; notched and
notchless displays

**Project Type**: desktop app (menu bar agent) with a Rust library and a helper
executable

**Performance Goals**: panel open < 100 ms; item menu < 200 ms after activation; bar
changes noticed < 1 s; scan 14–36 ms (spike)

**Constraints**: idle ≈ 0 % CPU and no timer wake-ups; no polling; no main-thread AX;
no Rust calls on hot paths; pointer moves only during an applied edit; no Screen
Recording; no network in the alpha; no plaintext data on disk

**Scale/Scope**: one person's bar, typically 10–40 items across 1–3 displays; four
surfaces (onboarding, panel, layout editor, settings)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Checked against the AGENTS.md principle sections listed in
[the constitution](../../.specify/memory/constitution.md).

| Section | Gate | Before research | After design |
| --- | --- | --- | --- |
| Product constraints 1: never break the menu bar | Every failure path releases hiding and input without a relaunch | Pass: divider released by macOS on exit | Pass: safe mode, permission-loss release (R7), two-sided mover watchdog, abort on mismatch |
| 2: no Screen Recording | No capture anywhere | Pass | Pass: icons from `NSRunningApplication` or SF Symbols (R10) |
| 3: calm, zero idle cost, pointer rules | No polling; pointer only in applied edits; hit-test; release on failure; right-click opt-in | Pass | Pass with one open verification: R7's notification must prove reliable in #13; otherwise the maintainer decides on a fallback before #20 |
| 4: private by construction, encrypted via kafkade-core | No network; no own encryption; no plaintext | Pass via D4 | Pass: `MemoryLayoutStore` until kafkade-core's key; the store refuses to open without one |
| 5: one place, not other apps' jobs | v1 scope only | Pass | Pass |
| 6: no copied code | Spike and other projects are references only | Pass | Pass: everything written fresh, including the test items app |
| 7: Apple-native | SwiftUI/AppKit; Developer ID, not the Mac App Store | Pass | Pass ([ADR 0003](../../docs/adr/0003-signing-sandbox-distribution.md)) |
| 8: incremental delivery | Only the v1 slice | Pass | Pass: Sparkle deferred until builds leave the Mac |
| 9: open source | AGPL; no personal data | Pass | Pass: fixtures anonymised; diagnostics write locally only |
| Working on the maintainer's Mac | Snapshot, test items, hands off during moves | Pass | Pass: quickstart's safety rules |
| Architecture boundaries | `ItemController` sole mechanism owner; pure core; separate store; serial actor | Pass | Pass: the contracts encode each rule |
| Spec-Driven Workflow | Spec accepted before planning | Pass (accepted 2026-12-26) | Pass: ADRs 0001–0003 accepted 2026-12-27 |
| Specs and releases; Git; PRs; CI | No commits or releases by agents; `CI Pass` gated only after proof | Pass | Pass |
| ADRs | Lasting trade-offs as Proposed ADRs | — | Pass: 0001–0003 accepted 2026-12-27 |

No violations; Complexity Tracking is empty.

## Project Structure

### Documentation (this feature)

```text
specs/001-v1-in-reach/
├── plan.md              # This file
├── research.md          # Phase 0
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1
├── contracts/           # Phase 1
│   ├── core-api.md
│   ├── item-controller.md
│   ├── mover-protocol.md
│   └── ui-surfaces.md
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks (not created by this command)
```

### Source Code (repository root)

```text
Cargo.toml                    # workspace: crates/*
rust-toolchain.toml
crates/
├── beret-core/               # pure: identity, planner, fit (+ proptest)
├── beret-store/              # kafkade-store, SQLCipher, schema v1
└── beret-ffi/                # UniFFI exports, uniffi-bindgen bin
apple/
├── project.yml               # XcodeGen; the generated .xcodeproj is ignored
├── BeretKit/                 # Swift package over the bindings (one serial actor)
│   ├── Sources/BeretKit/     # Generated/ and BeretFFI.xcframework ignored
│   └── Tests/BeretKitTests/
├── beret/                    # the app target
│   ├── App/                  # lifecycle, AppState, onboarding, settings
│   ├── MenuBar/              # MenuBarModel, ItemController, MenuBarAgent27Controller,
│   │                         #   AXTreeSource, divider and beret items, mover client
│   ├── Notch/                # NotchGeometry
│   ├── Panel/                # NSPanel + SwiftUI, hotkey
│   ├── Layout/               # editor, LayoutStore (memory, encrypted)
│   └── Resources/            # asset catalog, Icon Composer icon (#2)
├── beret-mover/              # helper executable, Contents/Helpers
├── beretTests/               # unit tests on anonymised fixtures
└── Tools/
    ├── BeretTestItems/       # development-only app with configurable status items
    └── beret-diagnostics/    # development CLI: snapshot, pointer-trace, input-state
scripts/
├── check-rust.sh
├── build-beretkit.sh
└── test-beretkit.sh
.github/workflows/ci.yml      # Markdown, Rust (Linux), Apple (macOS) → CI Pass
```

**Structure Decision**: a Rust workspace at the root and Apple code under `apple/`, as in
cork and rook. The app, helper and development tools are separate targets, so the tools
never ship and the helper runs in its own process. `spike/` stays untouched as reference
and is removed when v1 replaces it.

## Complexity Tracking

None.

## Architecture decisions

- [ADR 0001](../../docs/adr/0001-menu-bar-mechanism.md) (Accepted): the macOS 27
  mechanism behind `ItemController`: AX read, divider hide, helper Cmd-drag, `AXPress`
  activation, self-check and safe mode.
- [ADR 0002](../../docs/adr/0002-rust-core-boundary.md) (Accepted): `beret-core`,
  `beret-store`, `beret-ffi`, `BeretKit`, and the boundary rules.
- [ADR 0003](../../docs/adr/0003-signing-sandbox-distribution.md) (Accepted): Developer
  ID with the hardened runtime, no App Sandbox, agent app, no network in the alpha.

## Data, security, and recovery design *(mandatory)*

- **Migrations and compatibility**: schema version 1 of `beret-store`, applied by
  kafkade-store's runner over SQLite's `user_version`; the layout's `schema_version` is
  independent of the app version. A store that fails to open or migrate is left
  untouched and the app shows everything with one notice. No real data until
  kafkade-core's Phase 4 (its rule), so v1 needs no migration from earlier data.
- **Failure and interruption handling**:
  - beret quits or crashes: macOS removes the divider; every item reappears; nothing to
    repair (the bar's order lives in MenuBarAgent).
  - Permission lost: divider collapsed, AX work stopped, one notice (R7).
  - Mover or app dies mid-drag: the survivor releases the button and modifiers and
    restores the pointer ([mover contract](contracts/mover-protocol.md)).
  - Mid-batch mismatch, user input, or timeout: the batch stops; `ApplyResult` lists the
    moves done so Undo can reverse them; the bar stays usable.
  - Unexpected AX tree: safe mode before anything is hidden.
  - Store write fails: the in-memory layout continues; nothing is written in plaintext.
- **Security boundaries**: Accessibility is the only permission; the helper shares the
  app's signature and grant and receives only geometry and pids; the store's key comes
  from kafkade-core's keychain package and crosses into Rust once, at open; no network;
  logs keep titles private and never list the bar ([R16](research.md#r16-logging-and-privacy)).
- **Unchanged guarantees**: System Settings › Menu Bar, MenuBarAgent's preferences, and
  every other app's preferences are never written; the camera and microphone indicators
  never move; Clock, Control Center and pills are never touched.

## Verification *(mandatory)*

Q = [quickstart.md](quickstart.md) scenario. Results and evidence are filled in during
implementation.

| Criterion | Command or procedure | Result | Evidence |
| --- | --- | --- | --- |
| FR-001 | `codesign -d --entitlements - beret.app` and Info.plist review: no Screen Recording use; Q1 | Pass | 2026-12-27, macOS 27.3 (26C62), debug build: entitlements only `get-task-allow` (debug); Info.plist has `LSUIElement` and no usage strings; Q1 asks for Accessibility only |
| FR-002 | Q1: no permission → explanation, Settings link, bar snapshot unchanged | Pass | 2026-12-27, macOS 27.3 (26C62): after `run-beret.sh --reset`, the explanation and the Settings button appeared; `beret-diagnostics snapshot` before and after listed the same items in the same order and placement (beret's own items aside), with one extra system element (an indicator, not an item); beret continued without a relaunch once allowed |
| FR-003 | `nettop -p beret` during Q2–Q5 shows no connections; no analytics or crash SDK among dependencies | Pending | |
| FR-004 | `nm` on the binary: no `CGWindowListCreateImage` or ScreenCaptureKit symbols; TCC shows no Screen Recording request | Pass | 2026-12-27, macOS 27.3 (26C62), debug build: `nm -u` on `beret` and `beret.debug.dylib` finds no screen-capture symbols; `otool -L` shows no ScreenCaptureKit |
| FR-005 | `beretTests` fixture tests for item states; Q2 and Q3 lists match the bar | Pending | |
| FR-006 | `cargo test -p beret-core identity` (proptest); Q3 relaunch of the multi-item test app | Pending | |
| FR-007 | Fixture test of coalescing; Q2: a test item added and removed shows within 1 s (signpost) | Pending | |
| FR-008 | Q2 (built-in) and Q5 (external) panel positions | Partial | 2026-12-27, macOS 27.3 (26C62), debug build: built-in display (1728 pt wide): panel at x 704–1024, centred under the notch; external display (Q5) not run |
| FR-009 | Q2: hidden and overflowed test items listed and marked | Partial | 2026-12-27, macOS 27.3, test items only: overflowed test items listed under Overflowed with the ember dot; nothing is hidden before US2, so Hidden is untested |
| FR-010 | Q2: a multi-item app's entries distinguishable | Pass | 2026-12-27, macOS 27.3, test items only: one app's six items read T1–T6; repeated titles get their position, e.g. "T1 (6)" |
| FR-011 | Q2 with `beret-diagnostics pointer-trace`: zero movement | Pass | 2026-12-27, macOS 27.3 (26C62), debug build, test items only: `beret-diagnostics pointer-trace` logged 0 moves across the 32 timed keyboard activations; with the mouse, the pointer stayed where the maintainer clicked |
| FR-012 | Q2 with the opt-in off and on | Partial | 2026-12-27, macOS 27.3, test items only: ⌥Return with the opt-in off shows the opt-in note and opens nothing; opt-in on waits for simulated clicks |
| FR-013 | Q2 keyboard only, and with VoiceOver | Pass | 2026-12-27, macOS 27.3 (26C62), debug build, test items only: ↑↓, Return, Esc and ⌥Return work from the keyboard; with VoiceOver the maintainer heard each row as it was selected, the Overflowed heading with VO keys, the opt-in note, and focus back in TextEdit after Esc (after the fix that moves VoiceOver's focus with the selection) |
| FR-014 | Q2: hotkey changed in Settings and used; beret's item opens the panel | Pass | 2026-12-27, macOS 27.3 (26C62), debug build: ⌃⌘B confirmed at setup opens and closes the panel; changed to ⌃⌥B in Settings and used, then set back (after the fix that sizes the Settings window); beret's item opens the panel |
| FR-015 | Q3: drag between and within sections; `cargo test -p beret-core planner` | Pending | |
| FR-016 | Q3: Clock and Control Center marked fixed with the link | Pending | |
| FR-017 | `cargo test -p beret-core fit`; Q3 fit warning | Pending | |
| FR-018 | Q3: notice before Apply; pointer-trace shows movement only during the apply, restored after | Pending | |
| FR-019 | Mover tests for a hit-test mismatch and a drop outside the bar; Q4 mis-grab | Pending | |
| FR-020 | Q4 crash mid-move (both processes); `beret-diagnostics input-state` | Pending | |
| FR-021 | Q3 with the camera on | Pending | |
| FR-022 | Q3 relaunches; Q5 logout and login | Pending | |
| FR-023 | Q4 Undo; `cargo test -p beret-core planner` undo property | Pending | |
| FR-024 | Q4 Reset against the recorded original order | Pending | |
| FR-025 | Q4 quit, kill -9, permission revoked: back within 1 s | Pending | |
| FR-026 | Q4: `defaults export com.apple.MenuBarAgent` diff; Settings › Menu Bar unchanged | Pending | |
| FR-027 | Q4 `BERET_SELFCHECK_FAULT=1`; fixture test with a changed tree | Pending | |
| FR-028 | Q5 external display, hot-plug | Pending | |
| FR-029 | Q5 launch at login | Pending | |
| FR-030 | Q5 idle hour with `top` and `powermetrics`; no repeating timers in code review | Pending | |
| FR-031 | `cargo test -p beret-store` (refuses to open without a key; the file is unreadable without it); `strings` on the database shows no bundle ids | Blocked: the app path needs kafkade-core's keychain package | |
| FR-032 | Schema review; `beret-store` test that only identities, order and sections are stored | Pending | |
| SC-001 | Q2 over every reachable test item | Pass | 2026-12-27, macOS 27.3 (26C62), debug build, test items only: every reachable test item (5 menus, 1 popover) opened from the panel by keyboard and by mouse |
| SC-002 | Q2 signposts over 20 runs, median and worst | Pass | 2026-12-27, macOS 27.3, test items only, 20 runs: `panel.open` median 8 ms, worst 12 ms (hotkey handler to window shown); choice to menu open median 112 ms, worst 158 ms (beret's `Item chosen` to the test app's `menu opened`, one log stream) |
| SC-003 | Q5 idle hour; typing and scrolling baseline in #27 | Pending | |
| SC-004 | A day of use with pointer-trace logging: zero beret-caused moves outside applies | Pending | |
| SC-005 | Q4 table, every fault, three runs each | Pending | |
| SC-006 | Q3 relaunches, Q5 logout, Q6 upgrade on a point release and a beta | Blocked: needs the next point release (the beta waits for the first distributed release, spec D6) | |
| SC-007 | Phase 0 must-pass re-run on stable and beta (#11, #29) | Pending (stable only until the first distributed release, spec D6) | |

## Revisions

- **Approved 2026-12-26 by the maintainer (Phase 1): signing during development.** ADR 0003 says
  "Developer ID from the first build". The maintainer's Mac has only an Apple
  Development identity, which is also stable, so the Accessibility grant survives
  rebuilds. Proposal: sign development builds with the team's Apple Development
  identity (team id in the ignored `apple/Config/Local.xcconfig`), and use Developer
  ID only for builds that leave the Mac. ADR 0003 updated to match.
- **Approved 2026-12-26 by the maintainer (Phase 2): the macOS 27.3 tree is one level
  deeper for Apple modules.** A read-only parse of the live bar showed Apple's modules as wrapper →
  `AXHostingView` → `AXMenuBarItem`, and one systemuiserver extra as `AXUnknown`. The
  source reads three levels and the parser accepts both; ADR 0001's self-check list
  updated to match. Also, while the native overflow is collapsed, overflowed items
  overlap, so a scan reports only "in overflow"; hidden versus overflowed comes from
  the layout's Hidden set (data-model.md `ItemState`).

- **2026-12-26 (Phase 3, after independent review): contract change.** The opt-in for
  secondary clicks governs simulated clicks only; an item's own `AXShowMenu` needs none
  (FR-012). Presses act on the live element the panel showed (element tokens, equal
  across reads on the live bar), not on a re-derived position. Recorded in
  contracts/item-controller.md. Reviewed by GPT-6.2 Sol (plan, then six implementation
  rounds) until no blocking issues remained.

- **Approved 2026-12-27 by the maintainer (T043): an indicator inside an Apple
  module's hosting view.** While an app uses Location Services, macOS 27.3 draws the
  location arrow inside Control Center's `AXHostingView`, next to its `AXMenuBarItem`,
  as an `AXImage` with identifier `location.fill`. The parser required exactly one child
  there, so beret fell into safe mode whenever the arrow appeared (twice in one hour of
  T043, each time for seconds; captured live with a throwaway AX watcher). Proposal:
  accept `AXImage` children beside the one item, count them as system elements, and
  keep refusing any other extra child. Implemented in `BarParser` with two fixture
  tests; ADR 0001's self-check list updated to match.
- **Fixed 2026-12-27 (T043): recovery after a failed read.** Live runs found that the
  safe-mode notice was a modal `NSAlert` shown inside the read chain, so no read (not
  the 1 s retry, not change-driven checks) ran until someone dismissed it; that a
  change-driven check failing during the retry window showed the notice at once; and
  that the AX observer only fired in the default run-loop mode. Now: the notice is a
  plain window that closes on recovery; only the retry's failure shows it; a retry that
  can't run clears the pending state; the observer is added in the common modes; and a
  launch-time `beretItemMissing` (macOS hadn't listed beret's item yet, seen twice) gets
  the same single retry before the notice. Verified live with `BERET_SELFCHECK_FAULT=1`
  (notice shown once as a window; a bar change still triggers a check) and on a real
  launch (`beretItemMissing`, then passed 1.1 s later, no notice). Reviewed twice by the
  code-review agent.

## Approval

<!--
  Only the maintainer approves. Implementation needs its own explicit
  authorization, recorded as a separate row.
-->

| Date | Gate | Decision |
| --- | --- | --- |
| 2026-12-26 | Plan | Accepted by the maintainer; ADRs 0001–0003 stay Proposed; implementation not yet authorized |
| 2026-12-26 | Implementation | Authorized by the maintainer (`/speckit-implement`); delivered phase by phase with a stop at each checkpoint |
| 2026-12-26 | Plan revisions | Both 2026-12-26 revisions (development signing, the deeper 27.3 tree) approved by the maintainer |
| 2026-12-27 | ADRs | ADRs 0001–0003 accepted by the maintainer |
| 2026-12-27 | Plan revision | The location indicator in Control Center's hosting view (T043) approved by the maintainer |
