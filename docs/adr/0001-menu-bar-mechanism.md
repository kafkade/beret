# 0001: The macOS 27 menu bar mechanism

**Status**: Accepted (2026-12-27; proposed 2026-12-26). Issue [#7](https://github.com/kafkade/beret/issues/7).

## Context

macOS 27 draws the whole status area in one MenuBarAgent window, so the per-item windows
older managers moved are gone. The Phase 0 spike ([report](../spike-report.md)) found a
mechanism built on public API on macOS 27.3 (26C62); Apple changed the menu bar rules
again in 27.4 for other managers, so whatever beret uses must be replaceable per release.

## Decision

1. **One boundary.** Only `ItemController` knows MenuBarAgent's Accessibility shape, the
   overflow identifiers, and how items are moved. The rest of the app sees items,
   identities, scans, and plans ([contract](../../specs/001-v1-in-reach/contracts/item-controller.md)).
2. **Read** MenuBarAgent's Accessibility window; **watch** with an `AXObserver` plus
   NSWorkspace and screen notifications, coalesced, never polled.
3. **Hide** with beret's own divider status item, whose length pushes everything left of
   it into macOS's overflow. macOS removes beret's items when beret stops, so quitting,
   crashing, or losing permission gives every icon back.
4. **Move** with a simulated Cmd-drag inside the bar, run by a short-lived helper process
   with watchdogs on both sides, hit-testing the intended item before pressing and
   validating the drop before releasing
   ([contract](../../specs/001-v1-in-reach/contracts/mover-protocol.md)). The pointer moves
   only during a layout edit the person applies, and is put back.
5. **Activate** with `AXPress` / `AXShowMenu`, never moving the pointer. Simulated
   secondary clicks are an opt-in.
6. **Self-check** at launch; if the tree doesn't look as expected, safe mode: show
   everything, move nothing, say so once. On 27.3 the expected shape is: MenuBarAgent's
   first window holds one `AXGroup` per item, wrapping the app's `AXButton`, an Apple
   module's `AXGroup`/`AXHostingView` around an `AXMenuBarItem`, or one systemuiserver
   extra reporting `AXUnknown`; the overflow button, live-activity pills and indicators
   sit outside the wrappers (verified read-only on the live bar, 2026-12-26). The one
   exception: while an app uses Location Services, the location arrow (`AXImage`
   `location.fill`) sits inside Control Center's `AXHostingView` beside its item. A
   hosting view may hold such `AXImage` indicators beside its one item; they count as
   indicators, and any other extra child still fails the check (found in T043, approved
   2026-12-27).
7. **Never** write other apps' or MenuBarAgent's preferences, use "Remove from Menu
   Bar", or use private frameworks or entitlements.

## Consequences

- No private API, so nothing a Developer ID app can't do; the dependency is on
  undocumented structure, which the self-check guards.
- The pointer moves for about 0.7 s per moved item during applies; a no-cursor move is
  still researched ([#14](https://github.com/kafkade/beret/issues/14)).
- Clock, Control Center, and live-activity pills can't be hidden; third-party
  secondary-click menus need the opt-in; on a full bar the native overflow button can't
  be removed, only made rare.
- Every macOS point release and beta re-runs the Phase 0 must-pass tests; a new
  behaviour gets a new `ItemController` implementation.

## Alternatives considered

Per-app `AXExtrasMenuBar` (slow, misses overflowed items); writing `NSStatusItem
VisibleCC` into other apps' defaults (needs their relaunch, survives a crash, changes the
person's settings); `postToPid` to MenuBarAgent (ignored); writing
`TrailingItemPreferredPositions` (ignored while MenuBarAgent runs); MenuBarAgent's
private services (need `com.apple.private.*` entitlements).
