# Contract: `ItemController`, the macOS menu bar boundary

The only Swift code that knows MenuBarAgent's Accessibility shape, the overflow
identifiers, and the Cmd-drag mechanism (AGENTS.md, "Architecture boundaries"). One
implementation per macOS behaviour; the alpha ships `MenuBarAgent27Controller`, the
mechanism from [research R4–R9](../research.md).

## Protocol (indicative)

```swift
protocol ItemController: Sendable {
    /// Checks the tree looks as this controller expects. Failure means safe mode.
    func selfCheck() async -> SelfCheckResult

    /// One full read of the bar: items right to left with frames, states, actions.
    func scan() async throws -> BarScan

    /// Change events, already coalesced; ends when permission is lost.
    func changes() -> AsyncStream<BarChange>

    /// Sets the divider so everything left of it is hidden. `0` releases all.
    @MainActor func setDividerLength(_ points: CGFloat)

    /// Opens an item's primary menu or popover. Never moves the pointer.
    func activate(_ item: ItemIdentity, secondary: Bool) async throws

    /// Runs a batch of moves in the mover helper. Aborts on the first mismatch.
    func apply(_ moves: [Move], notice: MoveNotice) async throws -> ApplyResult
}
```

## Guarantees

- **No main-thread AX.** `scan`, `activate` and the observer run on a dedicated serial
  executor; `AXPress` may block while a menu is open.
- **No polling.** `changes()` is driven by the AX observer, NSWorkspace, and screen
  notifications only ([R5](../research.md#r5-watching-without-polling)).
- **Self-check first.** Until `selfCheck()` passes, `setDividerLength` is held at 0 and
  `apply` throws.
- **Fail safe.** On permission loss (R7), any unexpected AX error during `scan`, or a
  failed self-check, the controller sets the divider to 0 before reporting.
- **Activation.** Runs on its own queue (not the scan queue, never the main thread),
  re-reads the bar and presses the element it located in that same read, using
  beret-core's identity rules. It refuses, rather than guesses, when the owning app's
  items changed since the panel was drawn, and drops requests from before access was
  lost. A primary request uses `AXPress`. A `secondary` request uses the item's own
  `AXShowMenu` when it offers one: that is not a simulated click, so it needs no opt-in
  (FR-012; amended 2026-12-26 after review). Otherwise it is refused unless the opt-in
  is on; with it on, it is the only path that may post a synthetic click outside
  `apply` (spec 001 task T061). A timeout means "uncertain" and is never retried.
- **Apply.** Delegates to `beret-mover` ([mover protocol](mover-protocol.md)); re-scans
  after every move; returns `completed`, or `aborted(reason, done: [Move])` so the caller
  can undo the moves that did happen.
- **Never** writes MenuBarAgent's or any other app's preferences, never uses "Remove
  from Menu Bar", never moves fixed items or the camera and microphone indicators.

## Self-check (macOS 27.3 expectations)

- `com.apple.MenuBarAgent` is running and `AXWindows[0]` exists.
- Its children are `AXGroup` wrappers each holding one `AXButton`, an
  `AXGroup`/`AXHostingView` around an `AXMenuBarItem` (Apple modules), or an `AXUnknown`
  systemuiserver extra.
- beret's own two items are found by pid, in the expected order (item right of divider).
- When items overflow, an element `menu-bar-overflow-indicator` or
  `menu-bar-overflow-indicator-expanded` exists.

Any difference: safe mode (nothing hidden or moved, one notice, a link to report).
