# Research: v1: in reach

Phase 0 of the [plan](plan.md). Each entry resolves an unknown from the Technical
Context. Evidence from the Phase 0 spike is in
[docs/spike-report.md](../../docs/spike-report.md) (macOS 27.3, 26C62); entries marked
**verify** are design choices whose platform behaviour is confirmed by the named issue
before the feature depending on it is built.

## R1: Toolchains

- **Decision**: Xcode 27.3 (27C47) with Swift 6.4 in the Swift 6 language mode (strict
  concurrency); deployment target macOS 27.0, `arm64` only. Rust 1.100.1 pinned in
  `rust-toolchain.toml`, edition 2024, `Cargo.lock` committed; UniFFI 0.33.0.
- **Rationale**: the versions installed on the maintainer's Mac and used by cork (Rust,
  UniFFI), so the family shares one toolchain.
- **Alternatives considered**: an older Swift language mode (gives up data-race checks
  on the AX and mover threads, where they matter most).

## R2: Project generation

- **Decision**: XcodeGen, `apple/project.yml`; the generated `.xcodeproj` is ignored.
- **Rationale**: rook and kora use it; the project file stays reviewable and free of
  merge noise.
- **Alternatives considered**: a committed `.xcodeproj` (unreviewable diffs); a pure
  Swift package app (no app bundle settings, helpers, or entitlements control).

## R3: Distribution, signing and sandbox

- **Decision**: Developer ID signing with the hardened runtime from the first build;
  no App Sandbox; `LSUIElement` agent app; notarisation scripted but run only for builds
  that leave the Mac. No Sparkle in the alpha (no network use at all), it lands after.
- **Rationale**: the Accessibility client and CGEvent posting beret needs don't work in
  the App Sandbox (the spike ran unsandboxed). The Accessibility grant is keyed to the
  code signature, so ad-hoc builds would lose it on every rebuild.
- **Alternatives considered**: sandbox plus a privileged helper (unnecessary
  complexity, no store requirement since beret isn't in the Mac App Store).

## R4: Reading the bar (`ItemController` for macOS 27)

- **Decision**: as measured in the spike: MenuBarAgent's `AXWindows[0]` → per-item
  `AXGroup` → the owning app's `AXButton` / `AXMenuBarItem` (pid → bundle id). One full
  scan per change, on a dedicated serial executor, never the main thread.
- **Rationale**: 14–36 ms per scan, includes overflowed items; the per-app
  `AXExtrasMenuBar` route misses overflowed items and takes 2–5 s.
- **Alternatives considered**: per-app `AXExtrasMenuBar` (slow, incomplete); private
  `MBUtilities` (needs a `com.apple.private.*` entitlement, impossible for Developer ID).

## R5: Watching without polling

- **Decision**: one `AXObserver` on MenuBarAgent (app and window) for
  `AXLayoutChanged` and `AXUIElementDestroyed`, NSWorkspace launch and terminate
  notifications, and `NSApplication.didChangeScreenParametersNotification`. Events are
  coalesced: the first event schedules one rescan 150 ms later; later events in that
  window join it. `AXValueChanged` (~1 Hz clock ticks) is ignored.
- **Rationale**: spike: 0.0 % CPU, 0 idle wake-ups, ~2 ms CPU per minute. The coalescing
  delay is triggered by an event, so it isn't polling; 150 ms keeps FR-007's 1 s budget.
- **Alternatives considered**: a periodic rescan (violates "no polling").

## R6: Hiding

- **Decision**: beret's divider `NSStatusItem`; everything left of it is pushed into the
  native overflow by its `length`, recalculated on every rescan from the free width. A
  separate, always-visible beret item to the divider's right opens the panel. On quit or
  crash macOS removes both items, which releases everything.
- **Rationale**: spike P0-2 and P0-6: hides one item of a multi-item app, released
  ~0.4 s after kill -9, MenuBarAgent prefs unchanged.
- **Alternatives considered**: writing other apps' `NSStatusItem VisibleCC` defaults
  (needs their relaunch, survives a crash, changes the person's settings).

## R7: Losing the Accessibility permission (**verify** in #13)

- **Decision**: observe the `com.apple.accessibility.api` distributed notification and
  re-check `AXIsProcessTrusted()` when it arrives (and on any AX call returning
  `kAXErrorAPIDisabled`); when trust is gone, collapse the divider to zero length and stop
  all AX work.
- **Rationale**: event-driven, no timer. The notification is posted when the trusted
  list changes; the check may need one short, event-triggered retry because the
  notification can arrive before the list is updated.
- **Alternatives considered**: a periodic trust check (polling). If #13 shows the
  notification is unreliable, a low-frequency check **only while items are hidden** is
  the fallback; it would be a constitution exception and goes to the maintainer first.

## R8: Moving items safely (**verify** in #21)

- **Decision**: a short-lived helper executable, `beret-mover`, embedded in the app and
  spawned per batch. It receives the batch over a pipe, performs each Cmd-drag with
  CGEvents posted to the HID tap, hit-tests the press point
  (`AXUIElementCopyElementAtPosition` must resolve to the intended item's process and
  element) and validates the drop point inside the bar before mouse-up. Watchdogs on
  both sides: the helper watches the app's pipe (EOF) and exits after releasing; the app
  watches the helper's exit (a dispatch process source) and releases. "Release" posts a
  left-mouse-up at the current location and a flags-changed event with no modifiers.
  The helper is attributed to beret as its responsible process, so it inherits beret's
  Accessibility grant (**verify**).
- **Rationale**: the spike found a kill -9 mid-drag left the button and Command held;
  a crash of either process now leaves the other to release. The pointer is restored and,
  where macOS allows an agent app to, hidden during the drag (**verify**; otherwise it is
  visible, with the notice FR-018 requires).
- **Alternatives considered**: drags in the app process (a crash leaves input held);
  `postToPid` to MenuBarAgent (ignored, spike); writing preferred positions (ignored
  while MenuBarAgent runs). A no-cursor move remains research (#14).

## R9: Activating items from the panel

- **Decision**: `AXPress` on the app's button, `AXShowMenu` on Apple items that offer
  it, called on the AX executor because `AXPress` blocks while a menu is open. The panel
  closes first. Items left of the divider are reachable while hidden (spike P0-4).
- **Rationale**: 9–169 ms, zero pointer movement.
- **Alternatives considered**: a synthetic click (moves the pointer; reserved for the
  secondary-click opt-in, FR-012).

## R10: The panel

- **Decision**: an `NSPanel` with `.nonactivatingPanel` and `.borderless`, at a level
  above the menu bar, hosting SwiftUI. Positioned below the notch from
  `NSScreen.safeAreaInsets` and `auxiliaryTopLeftArea` / `auxiliaryTopRightArea`, or below
  the menu bar on displays without them, on the screen containing the pointer. Each entry
  uses the owning app's icon (`NSRunningApplication.icon`) or an SF Symbol for known Apple
  items, never a capture.
- **Rationale**: keeps the frontmost app frontmost, so the item's menu opens for the
  right app; no Screen Recording.
- **Alternatives considered**: a popover from beret's item (tied to the item's position,
  awkward on other displays).

## R11: Global hotkey

- **Decision**: Carbon `RegisterEventHotKey`.
- **Rationale**: system-wide, consumes the keystroke, and needs no Input Monitoring.
- **Alternatives considered**: `NSEvent` global monitors (can't consume the event);
  a CGEvent tap (needs Input Monitoring, a second permission).

## R12: Launch at login

- **Decision**: `SMAppService.mainApp`.
- **Rationale**: the supported API since macOS 13, shown in System Settings › Login Items.

## R13: Rust core and the boundary

- **Decision**: three crates: `beret-core` (pure: identity matching, layout planning,
  fit), `beret-store` (on `kafkade-store` v0.1.0 by git tag, as fond and toku), and
  `beret-ffi` (UniFFI exports of both). `BeretKit`, a Swift package, wraps the generated
  bindings behind one serial actor. Default `panic = "unwind"` so UniFFI turns panics
  into errors. The core is called only when the item set or the layout changes.
- **Rationale**: the architecture boundaries in AGENTS.md; the spike measured no launch
  or memory cost from linking Rust.
- **Alternatives considered**: Swift only (loses the isolated, property-tested planner
  and identity logic that are easiest to get wrong); the store inside the core (breaks
  purity).

## R14: Encrypted storage before kafkade-core's encrypted storage (D4)

- **Decision**: a `LayoutStore` protocol with two implementations. `EncryptedLayoutStore`
  uses `beret-store`: SQLite through SQLCipher with schema version 1 applied by
  kafkade-store's runner, and a key from kafkade-core's keychain package once kafkade-core
  releases it (its Phase 1). Until then, development builds use `MemoryLayoutStore`,
  which writes nothing to disk: the bar's order still lives in MenuBarAgent, and the
  layout, undo and original order last only while beret runs. `beret-store`'s own tests
  run on bundled SQLCipher with test keys.
- **Rationale**: honours D4 and FR-031 (nothing in plaintext, no beret-specific
  encryption) without blocking the rest of the alpha.
- **Alternatives considered**: plaintext during development (violates FR-031); a
  beret-owned Keychain key (beret-specific encryption, rejected by the owner).

## R15: Testing strategy

- **Decision**:
  - Rust: `cargo test` with property tests (`proptest`) for the planner and identity.
  - Swift: Swift Testing in `BeretKit` and an app unit-test target. Menu bar logic runs
    against an `AXTreeSource` protocol with anonymised JSON fixtures (bundle ids such as
    `com.example.multi`), never a real listing.
  - On the Mac: `BeretTestItems.app`, a development-only app with configurable status
    items (one, several, changing titles), written fresh (the spike's is reference only).
    Manual and scripted procedures follow [quickstart.md](quickstart.md), with the bar
    snapshot before and compared after.
  - No XCUITest against the live menu bar in the alpha.
- **Rationale**: the bar is the maintainer's live bar; fixtures keep logic testable in
  CI, and real-bar checks stay deliberate.

## R16: Logging and privacy

- **Decision**: `os.Logger` with item titles and descriptions always `.private`; logs
  name only owning bundle ids involved in a failure, never a full listing; no
  analytics, no crash reporting.
- **Rationale**: FR-003, the spec's privacy section; titles can carry personal text.

## R17: Fit warning

- **Decision**: computed in `beret-core` from the live widths of Shown and fixed items,
  the spacing measured from their frames, and the free width beside the notch from
  `NotchGeometry`.
- **Rationale**: pure logic; called only when the layout or widths change.
