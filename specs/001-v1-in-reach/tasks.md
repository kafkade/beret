---

description: "Tasks for spec 001, v1: in reach"
---

# Tasks: v1: in reach

**Input**: Design documents from `specs/001-v1-in-reach/` ([spec](spec.md), [plan](plan.md),
[research](research.md), [data model](data-model.md), [contracts](contracts/),
[quickstart](quickstart.md))

**Prerequisites**: spec accepted 2026-12-26; plan accepted 2026-12-26. Implementation
needs the maintainer's separate authorization (constitution III).

**Tests**: included where the plan's [verification table](plan.md#verification-mandatory)
names them (Rust property tests, Swift fixture tests, boundary and mover tests). On-Mac
checks follow the quickstart's safety rules: snapshot the bar first, use
`BeretTestItems.app`, hands off during moves, compare after.

**Organization**: by user story. US1 (panel, P1) is the MVP. US2 (layout, P2) and US3
(recovery, P1 with US2) are built in that order but **ship together**: nothing that hides
or moves an item is released without US3. US4 (everywhere, P3) follows.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: US1–US4 from the spec
- Issue numbers (#n) link each group to the alpha roadmap ([docs/roadmap.md](../../docs/roadmap.md))

## Path Conventions

Rust workspace at the root (`crates/`), Apple code under `apple/`, scripts in `scripts/`,
as in the plan's [project structure](plan.md#project-structure).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: workspace, project, packaging and CI (#6, #9, #10)

- [x] T001 Create the Cargo workspace in `Cargo.toml` (resolver 3, edition 2024, `license = "AGPL-3.0-only"`, `publish = false`, workspace deps `uniffi = "0.33.0"`, `thiserror`, `proptest`, `kafkade-store` by git tag `v0.1.0`; release profile keeps `panic = "unwind"`) and `rust-toolchain.toml` (channel 1.100.1, rustfmt, clippy, target `aarch64-apple-darwin`) (verified: cargo generate-lockfile; scripts/check-rust.sh passed)
- [x] T002 [P] Create crate skeletons `crates/beret-core/` (no dependencies beyond `thiserror`), `crates/beret-store/` and `crates/beret-ffi/` (with `src/bin/uniffi-bindgen.rs`), each with `Cargo.toml` and an empty `src/lib.rs` (verified: scripts/check-rust.sh passed; beret-store stays empty until T080)
- [x] T003 [P] Write `scripts/check-rust.sh`: `cargo fmt --all --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (verified: bash scripts/check-rust.sh passed, no warnings)
- [x] T004 Write `apple/project.yml` (XcodeGen): app target `beret` (bundle id `com.kafkade.beret`, macOS 27.0, `arm64`, `LSUIElement`, hardened runtime, Swift 6 language mode), tool target `beret-mover` copied to `Contents/Helpers`, unit-test target `beretTests`, development targets `BeretTestItems` and `beret-diagnostics` (never embedded in the app); signing from `apple/Signing.xcconfig`, which includes an ignored `apple/Signing.local.xcconfig` holding the team id ([ADR 0003](../../docs/adr/0003-signing-sandbox-distribution.md)) (verified: xcodegen --spec apple/project.yml; xcodebuild build of beret, BeretTestItems, beret-diagnostics succeeded. Signed with the Apple Development identity: see the plan's proposed revision)
- [x] T005 [P] Extend `.gitignore` with `apple/*.xcodeproj/`, `apple/Signing.local.xcconfig`, `apple/BeretKit/Sources/BeretKit/Generated/`, `apple/BeretKit/BeretFFI.xcframework/`, `apple/BeretKit/.build/` (verified: git check-ignore lists Local.xcconfig, BeretFFI.xcframework, .build, target)
- [x] T006 [P] Create `apple/BeretKit/Package.swift` (macOS 27, binary target `BeretFFI.xcframework`, library `BeretKit`, test target `BeretKitTests`) and `scripts/build-beretkit.sh` (builds `beret-ffi` for `aarch64-apple-darwin`, generates Swift bindings into `Sources/BeretKit/Generated/`, assembles the xcframework) and `scripts/test-beretkit.sh` (verified: scripts/build-beretkit.sh then scripts/test-beretkit.sh: 3 tests, then 1 panic test, passed)
- [ ] T007 [P] Write `.github/workflows/ci.yml`: jobs `Markdown` (Node from `.node-version`, checksum-verified), `Rust` (Linux, `scripts/check-rust.sh`), `Apple` (macOS: build-beretkit, test-beretkit, `xcodegen`, unsigned `xcodebuild build` and `test` of `beretTests`), and aggregate `CI Pass`; `actions/checkout` SHA-pinned, read-only permissions; add `github-actions` to `.github/dependabot.yml` (status: written and checked locally (YAML parses; the same commands pass); not yet run on GitHub, which needs the maintainer's push and a runner with Xcode 27 (MACOS_RUNNER))
- [x] T008 Update the "Validate" and "CI and branch protection" sections of `AGENTS.md` and the "Checks" section of `CONTRIBUTING.md` with the commands from T003, T006 and T007 (verified: npm run lint:markdown passed)

**Checkpoint**: `bash scripts/check-rust.sh`, `bash scripts/build-beretkit.sh`, `xcodegen --spec apple/project.yml` and an empty app build pass locally and in CI.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: core types, the boundary, `ItemController`, reading and watching the bar, and the development tools every story needs (#15, #16, #10)

**⚠️ CRITICAL**: no user story work begins until this phase is complete

- [x] T009 Define the core records and enums from [contracts/core-api.md](contracts/core-api.md) in `crates/beret-core/src/model.rs`: `ItemIdentity` (data-model.md `ItemIdentity.bundle_id`, `ItemIdentity.key`), `Section`, `LiveItem`, `BarSnapshot`, `Layout` (data-model.md `Layout.schema_version`, `Layout.shown`, `Layout.hidden`), `Move` (data-model.md `Move.item`, `Move.target`), `Plan`, `Fit`, `Match`, `BeretError` (verified: cargo test -p beret-core passed)
- [x] T010 [P] Implement `validate_layout` in `crates/beret-core/src/layout.rs` enforcing data-model.md `Layout.shown`/`Layout.hidden` (an identity at most once across both) and `Layout.schema_version` (unknown versions rejected), with unit tests (verified: cargo test -p beret-core layout (3 tests) passed)
- [x] T011 Implement `assign_identities` and `match_identities` in `crates/beret-core/src/identity.rs` per data-model.md `ItemIdentity.key` (ordinals right to left within each app) and `IdentityMatch` (ax before ordinal; never two saved identities on one item; ambiguous reported, not guessed) (verified: cargo test -p beret-core identity (4 unit tests) passed)
- [x] T012 [P] Property tests for T011 in `crates/beret-core/tests/identity.rs`: relaunch, reorder, a new sibling item, a vanished item, changing titles (titles never part of identity) (verified: cargo test -p beret-core --test identity (5 properties) passed)
- [x] T013 Export T009–T011 through UniFFI in `crates/beret-ffi/src/lib.rs`, every function returning `Result<_, BeretError>` (verified: cargo test -p beret-ffi (2 tests) passed; bindings generated)
- [x] T014 Implement the `BeretCore` actor in `apple/BeretKit/Sources/BeretKit/BeretCore.swift`: the single serial actor wrapping the generated bindings, mapping `BeretError` to Swift errors (verified: scripts/test-beretkit.sh passed)
- [x] T015 [P] Boundary tests in `apple/BeretKit/Tests/BeretKitTests/BoundaryTests.swift`: calls run off the main thread, and a deliberate panic in a debug-only export surfaces as `BeretError.Internal`, not a crash (verified: BeretCorePanicTests passed in its own pass; calls assert off-main)
- [x] T016 [P] Logging in `apple/beret/App/Log.swift`: `os.Logger` categories; titles and descriptions always `.private`; helpers that log only bundle ids for failures ([research R16](research.md#r16-logging-and-privacy)) (verified: builds; titles are never logged in Phase 2 code)
- [x] T017 [P] `AppState` in `apple/beret/App/AppState.swift` with the transitions of data-model.md `AppState` (`untrusted`, `self_check`, `ready`, `applying`, `safe_mode`) (verified: AppPhaseTests passed)
- [x] T018 Define `ItemController`, `BarScan`, `BarChange`, `SelfCheckResult`, `MoveNotice` and `ApplyResult` in `apple/beret/MenuBar/ItemController.swift` per [contracts/item-controller.md](contracts/item-controller.md) (verified: builds; selfCheck and scan now; activate joins with T032 and apply with T052; changes come from BarWatcher and the divider from BeretStatusItems (documented in the protocol))
- [x] T019 [P] `AXExecutor` in `apple/beret/MenuBar/AXExecutor.swift`: a dedicated serial executor; all AX calls go through it, never the main thread (verified: the controller is an actor on its own DispatchSerialQueue; dispatchPrecondition(.notOnQueue(.main)) in selfCheck and scan; tests passed)
- [x] T020 [P] `AXTreeSource` protocol and its live implementation in `apple/beret/MenuBar/AXTreeSource.swift`, plus a fixture implementation and anonymised JSON fixtures (bundle ids such as `com.example.multi`, a full bar, an overflowed bar, a changed tree) in `apple/beretTests/Fixtures/` (verified: fixtures decode in BarParserTests; live source read the real 27.3 bar (read-only, counts only) after deepening to three levels)
- [x] T021 `MenuBarAgent27Controller.scan()` in `apple/beret/MenuBar/MenuBarAgent27Controller.swift`: MenuBarAgent's `AXWindows[0]` → wrappers → buttons, mapping to data-model.md `MenuBarItem.identity`, `MenuBarItem.pid`, `MenuBarItem.frame`, `MenuBarItem.state` (`ItemState`, overflow test: left of the overflow button when collapsed), `MenuBarItem.label`, `MenuBarItem.actions`, `MenuBarItem.is_beret`; fixed items marked (Clock, Control Center, pills, camera and microphone indicators) (verified: BarParserTests passed; live read: 18 items, 2 in overflow, Clock and Control Center fixed, 1 system element)
- [x] T022 `selfCheck()` in `MenuBarAgent27Controller.swift` with the expectations listed in the contract; failure enters `safe_mode`; `BERET_SELFCHECK_FAULT=1` forces failure in debug builds only (FR-027) (verified: BarParserTests self-check cases and MenuBarModelTests safe-mode cases passed)
- [x] T023 `BarWatcher` in `apple/beret/MenuBar/BarWatcher.swift`: one `AXObserver` on MenuBarAgent (`AXLayoutChanged`, `AXUIElementDestroyed`), NSWorkspace launch/terminate, screen-parameter changes; coalesce into one rescan 150 ms after the first event; ignore `AXValueChanged`; no repeating timers ([research R5](research.md#r5-watching-without-polling)) (verified live 2026-12-27: test items added and removed were noticed and re-read within ~1 s (log "Self-check passed: 26 items… 19 items"); no polling)
- [x] T024 `MenuBarModel` in `apple/beret/MenuBar/MenuBarModel.swift`: owns the latest scan, publishes items to the UI on the main actor, calls `BeretCore.matchIdentities` only when the item set changes (verified: MenuBarModelTests passed)
- [x] T025 [P] Fixture tests in `apple/beretTests/MenuBarModelTests.swift`: item states, multi-item identities, coalescing of bursts, self-check failure → `safe_mode` (verified: xcodebuild test -scheme beret: 11 tests in 4 suites passed, signed and unsigned)
- [x] T026 `BeretStatusItems` in `apple/beret/MenuBar/BeretStatusItems.swift`: beret's own item and the divider (length 0, held at 0 until self-check passes), with stable autosave names so macOS keeps their positions across relaunch (verified live 2026-12-27: beret's item appears (in the native overflow on a full bar; see T049) and the self-check finds it)
- [x] T027 [P] `BeretTestItems` app in `apple/Tools/BeretTestItems/`: configurable status items (count, several per app, changing titles, reshuffle on demand), each with a menu and a popover; written fresh, not from `spike/` (verified live 2026-12-27: six test items with menus and a popover, adding and removing items from their menus)
- [x] T028 [P] `beret-diagnostics` in `apple/Tools/beret-diagnostics/main.swift`: `snapshot` (order and hidden set, printed locally, never committed), `pointer-trace` (logs pointer moves with timestamps), `input-state` (reports held mouse buttons and modifier flags) (verified: snapshot read the live bar; input-state reported nothing held; pointer-trace writes line-buffered output)

**Checkpoint**: the app launches as an agent, passes or fails its self-check, shows beret's item, and `MenuBarModel` lists every item with correct states; nothing is hidden or moved yet. (The live part of this checkpoint is deferred to T029 by the maintainer, 2026-12-26.)

---

## Phase 3: User Story 1 - Reach any icon from the panel (Priority: P1) 🎯 MVP

**Goal**: a panel beneath the notch lists every item that isn't visible and opens any of them with no pointer movement (#9 onboarding, #17, #18, #19)

**Independent Test**: quickstart [Scenario 1 and 2](quickstart.md#scenario-2-reach-everything-from-the-panel-us1): with a full bar and nothing hidden by beret, open the panel with the hotkey, activate each overflowed test item, confirm its menu opens and the pointer never moves

- [ ] T029 [US1] Accessibility onboarding (also completes the deferred Phase 2 live checks for T023, T026, T027: beret's item appears, the self-check passes on the live bar, and test items appearing or vanishing are noticed within 1 s; run with `bash scripts/run-beret.sh --reset`) in `apple/beret/App/Onboarding/AccessibilityOnboardingView.swift`: why beret needs Accessibility, that it never needs Screen Recording, a button opening the Privacy & Security › Accessibility pane; the bar is untouched until trust is granted; continue without relaunch when granted (FR-001, FR-002) (status: implemented (onboarding, request to be listed, continues without relaunch when trust arrives); the live run, with the deferred T023/T026/T027 checks, is the maintainer's)
- [x] T030 [US1] `TrustMonitor` in `apple/beret/App/TrustMonitor.swift`: `AXIsProcessTrusted()` at launch and on the `com.apple.accessibility.api` distributed notification (one event-triggered re-check), driving `AppState` ([research R7](research.md#r7-losing-the-accessibility-permission-verify-in-13)) (verified: TrustMonitorTests passed (change reported, one coalesced follow-up read, no timer loop); reliability of the notification on the live Mac is spike T063/#13)
- [x] T031 [P] [US1] `NotchGeometry` in `apple/beret/Notch/NotchGeometry.swift` producing data-model.md `DisplayGeometry.display_id`, `DisplayGeometry.menu_bar_rect`, `DisplayGeometry.notch_rect` and `DisplayGeometry.status_area_width` from `safeAreaInsets` and the auxiliary top areas, for the built-in display (verified: NotchGeometryTests passed (the live 27.3 built-in display, a notchless external display with a negative origin, an inset smaller than the notch band, off-screen auxiliary areas, a hidden menu bar))
- [x] T032 [US1] `activate(_:secondary:)` in `MenuBarAgent27Controller.swift`: `AXPress`, or `AXShowMenu` where data-model.md `MenuBarItem.actions` offers it, on `AXExecutor`; opens and closes the native overflow through AX when needed; refuses `secondary` unless data-model.md `Settings.secondary_click_opt_in` is on (FR-011, FR-012) (verified: ItemLocatorTests and ActivationWorkerTests passed: the element the panel showed is pressed (element tokens, equal across reads on the live bar), same-label and untitled sibling swaps, relaunches, beret-core identity rules byte for byte, AXShowMenu without the opt-in, refusals without one, apiDisabled, uncertain, stale requests, and scans continuing while a press is held open. FR-011 on overflowed items is confirmed only by T043)
- [ ] T033 [P] [US1] `ItemIcon` in `apple/beret/Panel/ItemIcon.swift`: the owning app's `NSRunningApplication.icon`, or an SF Symbol for known `com.apple.menuextra.*` items; never a capture (FR-004) (status: implemented and builds; checked by eye in T043)
- [x] T034 [US1] `PanelModel` in `apple/beret/Panel/PanelModel.swift`: hidden items, then overflowed ones (marked), labels that distinguish items of one app, the empty state, and the "needs the opt-in" mark for secondary-only items (FR-009, FR-010) (verified: PanelModelTests passed)
- [x] T035 [P] [US1] Tests in `apple/beretTests/PanelModelTests.swift` on fixtures: ordering, marks, distinguishable labels, empty state (verified: 7 PanelModelTests passed)
- [ ] T036 [US1] `PanelWindow` in `apple/beret/Panel/PanelWindow.swift`: non-activating borderless `NSPanel` above the menu bar, positioned below the notch (or the menu bar) on the screen with the pointer from `NotchGeometry`, never over the camera and microphone indicators; closes on Esc, the hotkey again, or an outside click (FR-008) (status: implemented; frame placement and clamping tested (PanelWindowFrameTests); focus handoff, outside clicks and close-before-press are checked in T043)
- [ ] T037 [US1] `PanelView` in `apple/beret/Panel/PanelView.swift` (SwiftUI) per [contracts/ui-surfaces.md](contracts/ui-surfaces.md) "The panel": arrow keys, Return/Space, Esc, VoiceOver labels; activation closes the panel then calls `activate` (FR-013); look from approved mockups (status: behaviour implemented (keyboard, VoiceOver labels and actions, scroll to selection, empty state); look: [mockup A with the brand accent](mockups/panel/README.md), chosen 2026-12-27 and built (section headers, velvet selection, ember dot for overflowed items, key hints; window height from `PanelView.height(for:)`); checked on screen in T043)
- [ ] T038 [US1] `Hotkey` in `apple/beret/Panel/Hotkey.swift` with Carbon `RegisterEventHotKey` storing data-model.md `Settings.hotkey`; conflicts explained ([research R11](research.md#r11-global-hotkey), FR-014) (status: implemented (exclusive registration, conflicts reported, new combo registered before the old is released); checked in T043)
- [ ] T039 [US1] beret's item click opens the panel, and its menu per the contract (Open Panel, Settings…, About, Quit; layout entries appear with US2/US3) in `apple/beret/MenuBar/BeretMenu.swift` (status: implemented; checked in T043)
- [ ] T040 [US1] Settings window in `apple/beret/App/Settings/SettingsView.swift`: hotkey recorder (data-model.md `Settings.hotkey`) and the secondary-click toggle (data-model.md `Settings.secondary_click_opt_in`, off by default); first-run hotkey suggestion to confirm (D3) in `apple/beret/App/Onboarding/HotkeySetupView.swift` (status: implemented (recorder, opt-in toggle, hotkey setup with ⌃⌘B suggested); development builds ask for the hotkey on each launch until encrypted storage exists (D4); checked in T043)
- [x] T041 [US1] `MemoryLayoutStore` and the `LayoutStore` protocol in `apple/beret/Layout/LayoutStore.swift` covering data-model.md `Settings.hotkey`, `Settings.launch_at_login`, `Settings.secondary_click_opt_in` (layout members are added in US2); nothing written to disk ([research R14](research.md#r14-encrypted-storage-before-kafkade-cores-encrypted-storage-d4)) (verified: builds and serves the settings; nothing written to disk)
- [x] T042 [US1] Signposts `panel.open` and `item.activate` in `PanelWindow.swift` and `MenuBarAgent27Controller.swift` (verified: signposts panel.open, item.activate and item.activate.ax, plus the log line used for timing, are in place; the measurement itself is T043)
- [x] T043 [US1] Run quickstart Scenarios 1 and 2 (including VoiceOver) and record results for FR-001, FR-002, FR-004, FR-008 to FR-011, FR-013, FR-014, SC-001, SC-002 in the Verification table of `specs/001-v1-in-reach/plan.md` (verified live 2026-12-27 on macOS 27.3 with beret's test items: latency (SC-002, 20 runs), zero pointer movement, keyboard and mouse activation, ⌥Return's opt-in note, Esc, the hotkey and an outside click closing the panel with typing back in TextEdit, the hotkey changed in Settings, and a VoiceOver walkthrough by the maintainer; results in the plan's Verification table. Found and fixed: the modal safe-mode notice blocking recovery, a launch race, the Settings window opening without content, and VoiceOver not following the keyboard selection; approved: the location indicator in Control Center's hosting view. Still open elsewhere: hidden items (US2), the external display (Q5), the secondary-click opt-in switched on)

**Checkpoint**: US1 works alone on the built-in display: the panel replaces the native overflow button with a calmer, keyboard-accessible way in. This is the MVP.

---

## Phase 4: User Story 2 - Choose what's shown, what's hidden, and the order (Priority: P2)

**Goal**: the layout editor mirrors the bar; edits are applied in one batch by a crash-safe mover (#20, #21, #22, #23, #26). Ships only together with Phase 5.

**Independent Test**: quickstart [Scenario 3](quickstart.md#scenario-3-choose-and-order-us2): hide one item of the multi-item test app, reorder two of its items, relaunch it and beret, and the bar still matches the editor

- [ ] T044 [P] [US2] `plan_layout` in `crates/beret-core/src/planner.rs` producing data-model.md `Plan.moves`, `Plan.undo` and `Plan.based_on`, with targets per data-model.md `Move.target`; fixed and beret items never planned (data-model.md `MenuBarItem.is_beret`); missing identities skipped
- [ ] T045 [P] [US2] Property tests in `crates/beret-core/tests/planner.rs`: plan applied to `based_on` gives the layout; undo after the plan gives `based_on`; fixed items never move; targets always inside the bar; plan length minimal for the enumerated small cases
- [ ] T046 [P] [US2] `fit` in `crates/beret-core/src/fit.rs` using widths, spacing and data-model.md `DisplayGeometry.status_area_width`, listing overflowing items leftmost first, with tests in `crates/beret-core/tests/fit.rs`
- [ ] T047 [US2] Export `plan_layout` and `fit` in `crates/beret-ffi/src/lib.rs` and wrap them in `BeretCore.swift`
- [ ] T048 [US2] Add data-model.md `Layout.shown`, `Layout.hidden`, `Layout.schema_version`, `LastChange` and `OriginalOrder` to `LayoutStore` and `MemoryLayoutStore` in `apple/beret/Layout/LayoutStore.swift`
- [ ] T049 [US2] (Transient reads: while items are added or removed, MenuBarAgent's tree briefly fails the shape check (an empty role, seen 3 times in 10 s on 2026-12-27; also an `AXApplication` element for 0.19 s as test items launched, seen by `scripts/spike-31-case.sh` the same day, which D5's signature doesn't cover yet: ask the maintainer whether the hold should include it); beret releases and recovers within ~1 s. Decided 2026-12-27, [spec D5](spec.md#d5-a-bar-that-briefly-cant-be-read-while-it-changes) C: on a failed read while `ready` and not applying, hold the divider at its last length for up to 1 s only when the failure is the mid-change signature (an empty-role element, the rest of the tree parsing, beret's item and divider where they were), recognised in `ItemController`; read again on the next change or after 1 s and release if it still fails; any other failure releases at once.) (Keep beret's own icon in reach: on a full bar macOS put it in the native overflow on first launch, 2026-12-27; the Shown section must keep it right of the divider and visible.) (Before any hiding: verify on the live bar that the divider sits left of beret's item once it has width; at zero length macOS 27.3 reports it 2 pt wide inside beret's item, so the self-check can't tell. If it's on the wrong side, fix its position before hiding anything.) `Divider` logic in `apple/beret/MenuBar/Divider.swift`: `setDividerLength` recomputed on every rescan from the free width so items left of it stay hidden as pills and new items come and go; held at 0 outside `ready`/`applying` (FR-022, [research R6](research.md#r6-hiding))
- [ ] T050 [US2] `beret-mover` in `apple/beret-mover/main.swift` per [contracts/mover-protocol.md](contracts/mover-protocol.md): JSON over stdin/stdout, overflow expand, hit-test before mouse-down, drop validated inside the bar, release (mouse-up plus empty flags) after every step, pointer restored and shown, stdin EOF/SIGTERM release and exit, 2 s step timeout, hardware-input abort via `.hidSystemState` counters (FR-019, FR-020)
- [ ] T051 [US2] `MoverClient` in `apple/beret/MenuBar/MoverClient.swift`: `posix_spawn` of the embedded helper, one at a time, a dispatch process source that posts the release events itself if the helper exits without `done`/`aborted`, closing stdin to abort
- [ ] T052 [US2] `apply(_:notice:)` in `MenuBarAgent27Controller.swift`: rescans between steps, aborts on mismatch, returns `ApplyResult` with the moves done; `AppState` `applying` during the batch
- [ ] T053 [P] [US2] Tests in `apple/beretTests/MoverClientTests.swift` with a stub helper: helper crash → release posted; app-side abort closes stdin; aborted results carry done moves
- [ ] T054 [US2] Verify on the Mac and record in `docs/spike-report.md` the research R8 items: the helper inherits beret's Accessibility grant; pointer hiding during drags; hardware-input detection without Input Monitoring; kill -9 of each process mid-drag leaves nothing held (`beret-diagnostics input-state`). Escalate any failure before T057
- [ ] T055 [US2] Mockups of the layout editor (light and dark, a full bar, fixed items, the fit warning, the Apply notice) shown to the maintainer, saved in `specs/001-v1-in-reach/mockups/`; build only after one is chosen
- [ ] T056 [US2] `LayoutEditorModel` in `apple/beret/Layout/LayoutEditorModel.swift`: rows in bar order including overflowed items; fixed items locked with the reason and the Settings › Menu Bar link; "New" badges for items not in data-model.md `Layout.shown`/`Layout.hidden`; dimmed kept identities of apps not running; fit warning from `fit` (FR-015, FR-016, FR-017)
- [ ] T057 [US2] `LayoutEditorView` and its window in `apple/beret/Layout/LayoutEditorView.swift`: drag within and between rows, keyboard alternatives, and **Apply** (D1) showing the pointer notice once per edit before calling `plan_layout` → `apply` (FR-018)
- [ ] T058 [P] [US2] Tests in `apple/beretTests/LayoutEditorModelTests.swift`: fixed items can't move, new and missing items, fit warning wiring
- [ ] T059 [US2] Record data-model.md `OriginalOrder` once before the first apply, and save the applied layout and data-model.md `LastChange` through `LayoutStore`, in `apple/beret/Layout/LayoutController.swift`
- [ ] T060 [US2] Add "Edit Layout…" to `BeretMenu.swift`
- [ ] T061 [US2] Secondary click with the opt-in on (FR-012) in `MenuBarAgent27Controller.swift`, using the mover's hit-test and release guarantees with a single click step, and the pointer put back
- [ ] T062 [US2] Run quickstart Scenario 3 with test items (and approved real items) and record FR-012, FR-015 to FR-019, FR-021, FR-022 in the Verification table of `specs/001-v1-in-reach/plan.md`

**Checkpoint**: layouts apply correctly, but don't release a build until Phase 5 is complete.

---

## Phase 5: User Story 3 - Never break the menu bar: undo, reset, recovery (Priority: P1 with US2)

**Goal**: undo, reset and every failure path give the icons back (#13, #20, #24)

**Independent Test**: quickstart [Scenario 4](quickstart.md#scenario-4-never-break-the-bar-us3): every fault in its table, three runs each, with no relaunch, nothing held, and MenuBarAgent's preferences unchanged

- [ ] T063 [US3] Run spike #13 (permission revocation during hiding and during a move, a failed update, logout and MenuBarAgent restart) and record results in `docs/spike-report.md`; if the trust notification in research R7 is unreliable, stop and ask the maintainer before any fallback
- [ ] T064 [US3] Permission loss in `TrustMonitor.swift` and `MenuBarAgent27Controller.swift`: collapse the divider before anything else, stop AX work, abort a running batch (closing the mover's stdin), notice once (FR-025)
- [ ] T065 [US3] Fail safe on unexpected AX errors during `scan` or `apply` in `MenuBarAgent27Controller.swift`: divider to 0 and `safe_mode`, never retry moves blindly (FR-027)
- [ ] T066 [US3] `Notices` in `apple/beret/App/Notices.swift`: the one-time notices from [contracts/ui-surfaces.md](contracts/ui-surfaces.md) "Notices" (safe mode, permission lost, drift, move aborted)
- [ ] T067 [US3] Undo in `apple/beret/Layout/LayoutController.swift`: data-model.md `LastChange` re-planned against the live bar, applied with the notice; after an aborted batch, offers undo of the moves done (FR-023)
- [ ] T068 [US3] Reset in `LayoutController.swift`: show every item and restore data-model.md `OriginalOrder`, then clear layout and last change (FR-024)
- [ ] T069 [US3] Drift (D2) in `apple/beret/Layout/DriftMonitor.swift`: compare the bar with the saved layout after rescans; keep hiding with no moves; offer "Restore your layout" once; move only if accepted (FR-022)
- [ ] T070 [US3] Add Undo Last Change, Restore Your Layout and Reset to macOS Default… to `BeretMenu.swift`
- [ ] T071 [P] [US3] Tests in `apple/beretTests/RecoveryTests.swift` on fixtures: permission loss and AX errors drive the divider to 0; drift detected without moves; undo and reset plans built from `LastChange` and `OriginalOrder`
- [ ] T072 [US3] Audit that beret never writes MenuBarAgent's, System Settings' or other apps' preferences (`grep` for `CFPreferencesSet`/`UserDefaults(suiteName:)` outside beret's own domain) and record it against FR-026
- [ ] T073 [US3] Run quickstart Scenario 4 (every fault, three runs) and record FR-020, FR-023 to FR-027 and SC-005 in the Verification table of `specs/001-v1-in-reach/plan.md`

**Checkpoint**: US2 and US3 together are releasable: icons can be hidden and ordered, and every failure gives them back.

---

## Phase 6: User Story 4 - Everywhere, from login (Priority: P3)

**Goal**: every display, hot-plug, launch at login, zero idle cost (#12, #17, #19, #27)

**Independent Test**: quickstart [Scenario 5](quickstart.md#scenario-5-everywhere-all-day-us4): external display, hot-plug, logout and login, an idle hour

- [ ] T074 [US4] Run spike #12 (external and mixed displays, hot-plug, Spaces, full screen, auto-hide, Sound and Spotlight) and record results in `docs/spike-report.md`
- [ ] T075 [US4] Extend `NotchGeometry.swift` to every connected display and to connect, disconnect and arrangement changes (data-model.md `DisplayGeometry.display_id`, `DisplayGeometry.notch_rect`); notchless displays use the menu bar (FR-008, FR-028)
- [ ] T076 [US4] `PanelWindow.swift`: open on the display with the pointer using that display's geometry, including full-screen Spaces and auto-hide per T074's findings
- [ ] T077 [US4] `LoginItem` in `apple/beret/App/LoginItem.swift` with `SMAppService.mainApp` stored as data-model.md `Settings.launch_at_login`; first-run choice in onboarding; at login the divider restores the Hidden section with no moves (FR-029, FR-022)
- [ ] T078 [US4] Idle audit: no repeating timers in `apple/beret/`, only event sources; measure an idle hour with `top` and `powermetrics` (FR-030, SC-003)
- [ ] T079 [US4] Run quickstart Scenario 5 and record FR-028 to FR-030 and SC-003 in the Verification table of `specs/001-v1-in-reach/plan.md`

**Checkpoint**: all four stories work on the built-in and an external display.

---

## Phase 7: Encrypted saved data (cross-story; app path blocked)

**Purpose**: FR-031 and FR-032 through kafkade-core (#25, D4). The crate is built and tested now; the app uses it only when kafkade-core releases its keychain package. Until then development builds keep `MemoryLayoutStore` and save nothing.

- [ ] T080 [P] `beret-store` in `crates/beret-store/src/lib.rs` per [contracts/core-api.md](contracts/core-api.md) "beret-store": `Store::open(path, key)` refuses without a key; schema version 1 applied by kafkade-store's runner; tables per data-model.md "Storage schema, version 1" storing only data-model.md `ItemIdentity.bundle_id`, `ItemIdentity.key`, `Layout.shown`, `Layout.hidden`, `LastChange`, `OriginalOrder` and the `Settings` fields (FR-032)
- [ ] T081 [P] Tests in `crates/beret-store/tests/store.rs` on bundled SQLCipher with test keys: refuses without a key; the file can't be read without it and `strings` finds no bundle ids; reset keeps settings; migration from empty to version 1; a corrupt file returns `BeretError::Store`
- [ ] T082 Export the store in `crates/beret-ffi/src/lib.rs` and wrap it in `apple/BeretKit/Sources/BeretKit/BeretStore.swift`
- [ ] T083 `EncryptedLayoutStore` in `apple/beret/Layout/EncryptedLayoutStore.swift`, obtaining the key from kafkade-core's keychain package; a failure to open leaves the bar fully shown with one notice. **Blocked** until kafkade-core releases that package; then add beret to kafkade-core's adopting apps (#4)

---

## Phase 8: Polish & Cross-Cutting Concerns

- [ ] T084 [P] Brand in the app (#2): Icon Composer `.icon` from `brand/assets/app-icon/layers/` on velvet in `apple/beret/Resources/`, accent colour, lowercase display name; PNGs checked with `sips -g hasAlpha`
- [ ] T085 [P] Menu bar symbol (#3): mockups at real size chosen by the maintainer, generated by `brand/build.py`, used by `BeretStatusItems.swift`
- [x] T086 [P] Ask the maintainer to accept ADRs 0001–0003 in `docs/adr/`, and apply any spike result (#11–#14) that changes them as a Proposed revision (verified: accepted by the maintainer 2026-12-27)
- [ ] T087 Performance pass (#27), results in `specs/001-v1-in-reach/plan.md`: signposts over 20 runs (SC-002), typing and scrolling against a baseline with beret quit (SC-003), a day of pointer-trace (SC-004)
- [ ] T088 Re-run the Phase 0 must-pass tests with the app on the current stable 27.x and the current beta (#11, SC-007), recorded per build in `docs/spike-report.md`
- [ ] T089 Upgrade test (#28, SC-006) per quickstart Scenario 6, recorded in `docs/spike-report.md`, when the next point release and a beta are available
- [ ] T090 Update `README.md` status and `docs/roadmap.md` to match what's built

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none.
- **Foundational (Phase 2)**: after Setup; blocks every story.
- **US1 (Phase 3)**: after Foundational. The MVP.
- **US2 (Phase 4)**: after Foundational; uses US1's `LayoutStore` (T041) and menu (T039). T054 gates T057.
- **US3 (Phase 5)**: after US2 (undo, reset and drift act on applied layouts); T063 gates T064. US2 and US3 ship together.
- **US4 (Phase 6)**: after US1; T074 gates T076.
- **Encrypted data (Phase 7)**: T080–T082 any time after Phase 2; T083 blocked on kafkade-core.
- **Polish (Phase 8)**: T084–T086 any time; T087–T089 after US1–US4; alpha sign-off (#29) after everything, including T083.

### Within Each Story

Core logic and its tests → bindings → Swift services → UI → on-Mac scenario and verification record.

### Parallel Opportunities

- Setup: T002, T003, T005, T006, T007 after T001.
- Foundational: T010, T012, T015–T017, T019, T020, T025, T027, T028 alongside the main chain T009 → T011 → T013 → T014 and T018 → T021 → T022 → T023 → T024 → T026.
- US1: T031, T033, T035 alongside T029/T030 and T032.
- US2: T044, T045, T046 (Rust) alongside T049–T053 (Swift mover) and T055 (mockups).
- Phase 7's T080–T081 and Polish T084–T086 alongside any story.

## Parallel Example: User Story 2

```bash
# Rust core and its tests:
Task: "plan_layout in crates/beret-core/src/planner.rs"
Task: "Property tests in crates/beret-core/tests/planner.rs"
Task: "fit in crates/beret-core/src/fit.rs with tests"

# Meanwhile, the Swift side:
Task: "beret-mover in apple/beret-mover/main.swift"
Task: "Mockups of the layout editor in specs/001-v1-in-reach/mockups/"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phases 1 and 2.
2. Phase 3 (US1): the panel, with nothing hidden or moved by beret.
3. **Stop and validate** with quickstart Scenarios 1 and 2; it can be the maintainer's daily build already.

### Incremental Delivery

1. Setup + Foundational → the bar is read and watched.
2. US1 → the panel (MVP).
3. US2 + US3 → hiding, ordering and recovery, validated together before any release.
4. US4 → every display and login.
5. Phase 7's app path when kafkade-core is ready; then the alpha sign-off (#29).

---

## Notes

- [P] tasks touch different files with no unfinished dependencies.
- Agents never commit (AGENTS.md "Git Policy"); the maintainer commits after review. This
  replaces the template's "commit after each task".
- Never use a real menu bar listing in fixtures, logs, mockups or commits.

## Completion rules

- Tick a task only after its check passes, and note the evidence on the task
  line, for example `- [x] T012 … (verified: cargo test -p core passed)`.
- If the implementation contradicts the plan, stop and propose a revision for
  the plan's "Revisions" section instead of changing the design silently.
- Follow the repository's Git policy; don't commit unless `AGENTS.md` allows
  it.

## Phase 9: Verification and documentation

- [ ] TV01 Fill the plan's Verification table with each command, result, and evidence
- [ ] TV02 Update directly related documentation and the changelog's Unreleased section
- [ ] TV03 Update the release contract or issue checklists only as far as the evidence supports
