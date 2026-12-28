# Feature Specification: v1: in reach

**Feature Branch**: none (Spec Kit's Git extension isn't installed; the maintainer creates branches)

**Created**: 2026-12-26

**Status**: Accepted

**Input**: Maintainer request (2026-12-26): the first spec, "v1: in reach", from
[docs/concept.md](../../docs/concept.md#v1-in-reach) and the Phase 0 decisions in
[docs/spike-report.md](../../docs/spike-report.md).

beret v1 keeps the menu bar icons a person chooses in reach on a notched Mac. It is
the whole first release; the notch shelf and everything after v1 are out of scope.
"Item" means one menu bar icon (status item); an app can own several.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Reach any icon from the panel (Priority: P1)

The menu bar is full. Some icons are hidden in macOS's overflow or by the person's
choice, so they can't be seen or clicked. The person presses beret's hotkey (or clicks
beret's own menu bar icon). A panel drops from beneath the notch listing every item
that isn't visible right now, each shown with its app's icon and name. They click one,
or pick it with the keyboard, and that item's menu or popover opens, exactly as if
they had clicked it in the bar. The pointer never moves.

**Why this priority**: This is the problem beret exists for: an icon you can't reach
is lost. On its own, with nothing hidden by beret, it already replaces the native
overflow button with something calmer and keyboard-accessible.

**Independent Test**: With a full bar on a notched Mac, beret running and nothing
hidden by beret, open the panel with the hotkey, activate each overflowed item in
turn, and confirm its menu opens and the pointer stays where it was.

**Acceptance Scenarios**:

1. **Given** a first launch without the Accessibility permission, **When** beret
   starts, **Then** it explains why it needs Accessibility (and that it never needs
   Screen Recording), links to the right System Settings pane, and changes nothing in
   the menu bar until the permission is granted.
2. **Given** items that have overflowed, **When** the person presses the hotkey,
   **Then** the panel opens beneath the notch within 100 ms and lists every item
   that isn't visible, each marked "overflowed" or "hidden".
3. **Given** the panel is open, **When** the person clicks an item or selects it with
   the arrow keys and presses Return, **Then** that item's menu or popover opens
   within 200 ms and the pointer doesn't move.
4. **Given** an app with several items, **When** the panel lists them, **Then** each
   appears separately and can be told apart.
5. **Given** the panel is open, **When** the person presses Esc, presses the hotkey
   again, or clicks elsewhere, **Then** it closes.
6. **Given** a third-party item whose secondary-click menu can't be opened without a
   simulated click, **When** the person asks for it, **Then** beret offers the
   opt-in setting (off by default) instead of moving the pointer.

---

### User Story 2 - Choose what's shown, what's hidden, and the order (Priority: P2)

The person opens the layout editor. It mirrors the real bar: every item in its current
order, split into Shown and Hidden, including items currently in the overflow. They
drag items between the sections and reorder them, including two items from the same
app. When they apply the edit, the real bar changes to match. beret warns them if
the Shown items won't fit beside the notch.

**Why this priority**: Choosing exactly which icons stay visible is the second half of
"in reach", and the reason to prefer beret over the native overflow. It depends on
Story 3's recovery being in the same build.

**Independent Test**: Hide one item of a multi-item app while its sibling stays shown,
reorder two items of one app, then relaunch that app and beret, and confirm the bar
still matches the editor.

**Acceptance Scenarios**:

1. **Given** the layout editor is open, **When** it appears, **Then** it shows every
   item with its owner, in the bar's current order, in Shown or Hidden.
2. **Given** an Apple item macOS won't let any manager move (on 27.3: Clock, Control
   Center, live-activity pills), **When** the editor shows it, **Then** it's marked
   fixed, explains that macOS keeps it in place, and links to System Settings › Menu
   Bar.
3. **Given** an edit that moves items, **When** the person applies it, **Then** beret
   says beforehand that the pointer will move briefly, moves only the items that need
   it, puts the pointer back, and the real bar matches the editor.
4. **Given** the Shown items are wider than the space beside the notch, **When** the
   person arranges them, **Then** the editor warns that some will overflow and which.
5. **Given** a layout was applied, **When** an owning app or beret relaunches,
   **Then** the bar still matches the layout without beret moving anything.
6. **Given** the camera or microphone is in use, **When** any layout is applied,
   **Then** their indicators stay visible.

---

### User Story 3 - Never break the menu bar: undo, reset, recovery (Priority: P1 with Story 2)

Whatever happens, the person gets their icons back. They can undo a layout change,
reset to how the bar was before beret changed anything, and if beret quits, crashes,
loses its permission, or meets a macOS version it doesn't understand, every hidden
icon comes back on its own and their macOS settings are untouched.

**Why this priority**: The first product principle. No build that hides or moves items
ships without it; it's listed after Story 2 only because there is nothing to recover
from until beret hides something.

**Independent Test**: With items hidden and reordered, force-quit beret during a hide,
a reorder and a reveal, revoke its Accessibility permission, and simulate an
unexpected menu bar structure; each time, confirm every item is back within a second
with no relaunch, no mouse button or modifier key is left held, and System Settings ›
Menu Bar is unchanged.

**Acceptance Scenarios**:

1. **Given** a layout change was applied, **When** the person chooses Undo, **Then**
   the bar returns to the layout before that change.
2. **Given** beret has changed the bar, **When** the person chooses Reset, **Then**
   every item is shown and the order recorded before beret's first change is
   restored.
3. **Given** items are hidden, **When** beret quits or is force-quit, **Then** every
   hidden item returns to the bar within 1 s, without relaunching anything.
4. **Given** beret is force-quit in the middle of moving an item, **When** it stops,
   **Then** no mouse button or modifier key stays held and the pointer is usable.
5. **Given** items are hidden, **When** the Accessibility permission is revoked,
   **Then** beret stops hiding and every item returns.
6. **Given** beret starts on a macOS build whose menu bar it can't read as expected,
   **When** its self-check fails, **Then** it hides and moves nothing, keeps the saved
   layout, and tells the person once, with a link to report it.
7. **Given** a move's target isn't the item beret expected (items overlap, the bar
   changed), **When** beret is about to press, **Then** it aborts the remaining moves,
   leaves the bar usable, and says what it couldn't do.

---

### User Story 4 - Everywhere, from login (Priority: P3)

beret works on every display: beneath the notch on a notched display, beneath the
menu bar elsewhere, and it follows displays being connected and disconnected. It can
start at login and stays out of the way all day.

**Why this priority**: Needed for daily use, but Stories 1 to 3 are testable on the
built-in display alone.

**Independent Test**: Connect and disconnect an external display while beret runs;
open the panel on each; log out and in with launch at login on.

**Acceptance Scenarios**:

1. **Given** a display without a notch, **When** the panel opens there, **Then** it
   drops from beneath the menu bar instead.
2. **Given** a display is connected or disconnected, **When** the panel next opens,
   **Then** it uses that display's geometry with no restart.
3. **Given** launch at login is on, **When** the person logs in, **Then** beret starts
   and reapplies the Hidden section without moving the pointer.
4. **Given** beret has run idle for an hour, **When** activity is measured, **Then** it
   used no measurable CPU and woke for nothing but menu bar changes.

---

### Edge Cases

- A new app adds an item while the bar is full: it lands where macOS puts it (often
  the overflow), appears in the panel, and is shown as new in the editor; beret
  doesn't move it on its own.
- System items appear and disappear (live-activity pills, Focus), changing the free
  width: beret follows the change and keeps the Shown/Hidden split.
- An item's title changes (a clock, a timer, a status): it keeps its identity.
- An app quits while it has a hidden item: the item leaves the panel and the editor
  keeps its place, ready for when it returns.
- The bar drifts from the saved layout (after a macOS update, logout, or the person
  Cmd-dragging an item): see D2; beret never moves the pointer unprompted.
- The person types or moves the mouse while beret is moving an item: the move is
  aborted safely and reported, not retried blindly.
- An item can be opened from the panel only by its primary action: the panel says so
  rather than simulating a secondary click, unless the opt-in is on.
- Menu bar auto-hide, full-screen apps and Spaces: the panel still opens on the active
  display (untested in Phase 0; must be tested).
- The native overflow button appears (some item doesn't fit): beret's panel covers what
  it shows, and the editor's fit warning explains why it appeared.
- Sound and Spotlight items, untested on 27.3: recorded as pass or fail before alpha.

## Requirements *(mandatory)*

### Functional Requirements

Permissions and privacy

- **FR-001**: beret MUST work with the Accessibility permission alone and MUST never
  request or need Screen Recording.
- **FR-002**: Without the Accessibility permission, beret MUST explain what it needs
  and why, link to the right System Settings pane, and change nothing in the bar.
- **FR-003**: beret MUST NOT use the network except to check for and download updates,
  and MUST have no account, analytics, or crash reporting.
- **FR-004**: beret MUST NOT capture the screen or read window contents; an item's own
  glyph is shown only if it can be read without capture.

Finding items

- **FR-005**: beret MUST find every menu bar item, its owning app, its position, and
  whether it is visible, hidden by beret, overflowed, or fixed by macOS.
- **FR-006**: beret MUST give each item an identity that survives the owning app and
  beret relaunching, including separate identities for each item of a multi-item app
  and for items whose titles change.
- **FR-007**: beret MUST notice items appearing, disappearing, and changing width within
  1 s, without polling.

The panel

- **FR-008**: The panel MUST open beneath the notch on a notched display and beneath the
  menu bar on other displays, on the display that has the pointer.
- **FR-009**: The panel MUST list every item that isn't visible right now: the Hidden
  ones and any Shown item that has overflowed, marked as such.
- **FR-010**: Each panel entry MUST show its app's icon and name, and distinguish items
  of the same app.
- **FR-011**: Activating an entry MUST open that item's primary menu or popover with no
  pointer movement.
- **FR-012**: Simulated secondary clicks on other apps' items MUST be an opt-in setting,
  off by default.
- **FR-013**: The panel MUST be fully usable from the keyboard and with VoiceOver: open,
  move between entries, activate, and close.
- **FR-014**: The panel MUST open from one global hotkey, which the person can change,
  and from beret's own menu bar item.

The layout

- **FR-015**: The layout editor MUST mirror the bar with two sections, Shown and Hidden,
  and let the person move items between them and reorder them by dragging, including
  items currently in the overflow.
- **FR-016**: Items macOS won't let any manager move MUST appear as fixed, with the
  reason and a link to System Settings › Menu Bar.
- **FR-017**: The editor MUST warn when the Shown items won't fit beside the notch, and
  name the items that will overflow.
- **FR-018**: beret MUST move the pointer only while applying a layout edit the person
  asked for, MUST tell them beforehand, and MUST put the pointer back afterwards.
- **FR-019**: Before each simulated press, beret MUST confirm it is pressing the intended
  item; each drop MUST stay inside the bar; after each move, beret MUST re-read the bar
  and abort the remaining moves on any mismatch.
- **FR-020**: Mouse buttons and modifier keys MUST be released after every move and on
  any failure, including beret stopping in the middle of a move.
- **FR-021**: The camera and microphone indicators MUST stay visible; beret never hides
  or moves them.
- **FR-022**: Hidden items MUST stay hidden across beret relaunching, the owning app
  relaunching, and login, without pointer movement, as long as macOS keeps the bar's
  order; when it doesn't, D2 applies.

Undo, reset, recovery

- **FR-023**: The person MUST be able to undo the last applied layout change.
- **FR-024**: The person MUST be able to reset: show every item and restore the order
  recorded before beret's first change.
- **FR-025**: When beret quits, crashes, or loses the Accessibility permission, every
  item it hid MUST return to the bar within 1 s without a relaunch.
- **FR-026**: beret MUST NOT change System Settings › Menu Bar choices or other apps'
  settings.
- **FR-027**: At launch, beret MUST check that it can read the menu bar as expected; if
  not, it MUST hide and move nothing, keep the saved layout, and tell the person once.

Everywhere, all day

- **FR-028**: beret MUST handle every connected display, including notchless and
  external ones, and follow displays being connected and disconnected.
- **FR-029**: beret MUST offer launch at login.
- **FR-030**: Idle, beret MUST use no measurable CPU and wake only for menu bar,
  display, or app launch and quit events.

Data

- **FR-031**: Everything beret saves (the layout, undo history, the original order,
  settings that name apps) MUST be encrypted at rest through kafkade-core, with no
  plaintext fallback.
- **FR-032**: Saved data MUST hold only what's needed to identify items (owning app,
  item identity, order, section), never images of the bar.

### Key Entities *(include if feature involves data)*

- **Menu bar item**: one icon in the bar. Owning app, identity, current position, state
  (visible, hidden by beret, overflowed, fixed by macOS), label for display.
- **Item identity**: what lets beret recognise an item again: the owning app plus an
  identifier the item carries, or its order among that app's items when it has none.
- **Layout**: the person's choice: Shown items in order and Hidden items in order, plus a
  version so later builds can read it.
- **Layout change**: the moves that turn the current bar into a layout, and the moves
  that undo them.
- **Original order**: the bar as it was before beret's first change; what Reset restores.
- **Display**: a screen's menu bar and notch geometry.
- **Settings**: hotkey, launch at login, the secondary-click opt-in.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With a full bar, every item that isn't visible can be opened in two
  actions (hotkey, then click or Return), with zero pointer movement, for 100 % of
  items whose primary action is reachable.
- **SC-002**: The panel opens in under 100 ms and an item's menu opens in under 200 ms
  after activation, with a full bar.
- **SC-003**: Idle for an hour: CPU averages about 0 % and there are no timer wake-ups;
  typing, scrolling, and pointer latency show no difference from a baseline with beret
  quit.
- **SC-004**: Over a day of normal use with no layout edits, the pointer is moved by
  beret zero times.
- **SC-005**: In fault injection (force-quit during a hide, a reorder and a reveal;
  permission revoked; a failed update), every hidden item is back within 1 s in 100 %
  of runs, no button or modifier is left held, and System Settings › Menu Bar is
  unchanged.
- **SC-006**: A saved layout survives the owning app relaunching, beret relaunching,
  logout and login, and an in-place macOS point update and the current beta, recorded
  per build. (The beta waits for the first distributed release, D6.)
- **SC-007**: Every Phase 0 must-pass test (P0-1 to P0-8) is re-run and recorded
  separately on the current stable macOS 27.x and the current beta before alpha. (The
  beta waits for the first distributed release, D6.)

## Assumptions

- The person uses a notched MacBook on macOS 27 or later, on Apple silicon; external
  and notchless displays are supported but secondary.
- The macOS 27.3 mechanism from Phase 0 is the starting point: Accessibility to find and
  press items, beret's own divider item to hide, and a simulated Cmd-drag to move
  items between sections and reorder. It sits behind one replaceable component, since
  a macOS update can change it.
- On a full bar, the native overflow button can't be removed by public means. Per the
  owner's decision it's minimised, not removed: the fit warning keeps it rare and the
  panel does its job.
- Apple items macOS won't let any manager hide are an accepted platform limit (owner).
- New items are left where macOS puts them; beret doesn't auto-sort.
- The panel opens on the display that has the pointer.
- Distribution is Developer ID with Sparkle updates; the update check is the only
  network use.

## Traceability *(mandatory)*

- **Release requirements**: V1-1 (Shown and Hidden, layout editor), V1-2 (the panel),
  V1-3 (notch-aware on every display), V1-4 (hotkey, launch at login), V1-5 (undo,
  reset, recovery) from [docs/concept.md](../../docs/concept.md#v1-in-reach), and the
  Phase 0 must-pass tests P0-1 to P0-8 as release gates. There is no
  `docs/release-alpha.md` yet ([AGENTS.md](../../AGENTS.md#spec-driven-workflow)).
- **Issue**: [#5](https://github.com/kafkade/beret/issues/5) (decisions and acceptance);
  tracking issue [#30](https://github.com/kafkade/beret/issues/30), milestone "Alpha —
  v1: in reach", summarised in [docs/roadmap.md](../../docs/roadmap.md).
- **Related ADRs**: None yet. Candidates while planning: the macOS 27.3 item mechanism
  (`ItemController`), and the Rust core boundary
  ([docs/concept.md](../../docs/concept.md#architecture)).

## Current behavior and evidence *(mandatory)*

There is no app. The evidence is the Phase 0 prototype in `spike/` on macOS 27.3
(26C62), from [docs/spike-report.md](../../docs/spike-report.md). Beta: not tested.

| Surface | Current behavior | Source |
| --- | --- | --- |
| Finding items (P0-1) | Pass: every item, owner and frame from MenuBarAgent's Accessibility window in 14–36 ms; identity stable across relaunch, falling back to app plus ordinal when items carry no identifier | spike-report "Must-pass results" 1; `spike/Sources/probe/` |
| Hiding (P0-2) | Pass with a conflict: one item of a multi-item app hidden and shown live via a divider item; each move needs a Cmd-drag (~0.7 s, pointer moves). Clock, Control Center and pills can't be hidden | spike-report 2 and "Apple items" |
| Reorder (P0-3) | Pass with the same conflict; order kept after the app relaunched. Logout and MenuBarAgent restart not tested | spike-report 3 |
| Activation (P0-4) | Partial: primary actions, menus and popovers open with no pointer movement in 9–169 ms; third-party secondary-click menus fail without a simulated click | spike-report 4 |
| Camera and mic (P0-5) | Pass: indicators sit outside the item row and never moved | spike-report 5 |
| Recovery (P0-6) | Partial: hiding released ~0.4 s after kill -9; a kill mid-drag left the button and Command held. Permission revocation and failed update not tested | spike-report 6 |
| Cost (P0-7) | Idle 0.0 % CPU, 0 wake-ups; menus under 200 ms. Panel open time and typing/scroll baseline not measured | spike-report 7 |
| Upgrade (P0-8) | Not run; plan in the report | spike-report "Upgrade test plan" |

## Data, security, and recovery *(mandatory)*

- **Persisted data and migrations**: new: the layout (a versioned record of Shown and
  Hidden items in order, by item identity), undo history, the original order, and
  settings. First version, so no migrations; later versions migrate through
  kafkade-store's runner. Item order itself also lives in macOS (MenuBarAgent), which
  beret reads but never writes directly.
- **Encryption, keys, and secrets**: all of the above encrypted at rest through
  kafkade-core; no beret-specific encryption and no plaintext fallback. kafkade-core's
  encrypted storage isn't built yet (its Phase 4), so see D4. No secrets are held.
- **Interruption and recovery**: hiding is held only while beret runs, so quitting,
  crashing or losing permission gives every item back. Moves run so that any failure
  releases buttons and modifiers; a crash mid-move must too (a separate short-lived
  mover with a watchdog is the spike's recommendation, decided in the plan). An
  unreadable bar at launch means beret shows everything and changes nothing.
- **Privacy**: logs and reports never include a full listing of the person's menu bar
  or item titles (which can carry personal text); at most the owning apps involved in a
  failure. No notifications beyond the one-time notices above. No network requests
  except updates.

## Out of scope

- v1.1: Always Hidden, hover to reveal, profiles.
- v2 and later: search, per-icon hotkeys, rules, automatic profiles, spacing and
  appearance, badges, and the notch shelf and its modules.
- Removing or restyling macOS's overflow button, and hiding Clock, Control Center,
  live-activity pills, or the camera and microphone indicators.
- Insider builds and the beta channel; the Mac App Store; Intel Macs; macOS before 27.
- Any notes feature.

## Decisions

### D1: How a layout edit reaches the bar

- **Options**: A: each drag in the editor moves the real item at once. B: edits stay in
  the editor until the person presses Apply; beret then makes the fewest moves in one
  go, hiding the pointer while it moves.
- **Recommendation**: B. The pointer moves once per deliberate edit instead of on every
  drag, the plan can be undone as a whole, and a failure stops one batch. Cost: the bar
  doesn't change live while dragging.
- **Status**: Decided 2026-12-26 (maintainer): B. Edits are batched and applied on Apply.

### D2: When the bar drifts from the saved layout

- **Options**: A: reapply automatically (moves the pointer without being asked). B:
  keep hiding with no pointer movement, and offer "Restore your layout" once; moves
  happen only when the person accepts. C: adopt the bar as the new layout silently.
- **Recommendation**: B. It keeps the owner's rule that the pointer moves only during
  deliberate edits, and never loses the saved layout.
- **Status**: Decided 2026-12-26 (maintainer): B. Keep hiding, offer "Restore your layout" once; move only when accepted.

### D3: Panel triggers and the default hotkey

- **Options**: A: hotkey and beret's own menu bar item, with a suggested hotkey the
  person confirms during setup. B: the same with no hotkey until the person sets one.
  C: also open on hovering the notch (the concept puts hover in v1.1).
- **Recommendation**: A. One hotkey is in V1-4 and should work after setup; hover stays
  in v1.1.
- **Status**: Decided 2026-12-26 (maintainer): A. Hotkey and beret's menu bar item, with a suggested hotkey confirmed during setup; hover stays in v1.1.

### D4: Encrypted storage before kafkade-core's Phase 4

- **Options**: A: build against kafkade-store (migration runner, test data only) now,
  and hold the alpha until kafkade-core's encrypted storage lands. B: alpha saves
  nothing of its own (layout only in macOS; no undo across relaunches, no Reset) until
  then. C: beret-specific encryption meanwhile.
- **Recommendation**: A. B drops V1-5 and C breaks the owner's rule. beret also needs
  adding to kafkade-core's roadmap and names policy as an adopting app.
- **Status**: Decided 2026-12-26 (maintainer): A. Build on kafkade-store with test data only; the alpha waits for kafkade-core's encrypted storage, and beret joins kafkade-core's adopting apps.

### D5: A bar that briefly can't be read while it changes

- **Context**: while an app adds or removes an item, MenuBarAgent's tree briefly fails
  the shape check (an element with an empty role; 3 times in 10 s on 27.3,
  2026-12-27). Today beret releases the divider, checks again after 1 s and recovers.
  With nothing hidden that's invisible; once beret hides, every such change would
  flash the hidden icons back for about a second. Quit, crash, lost permission and a
  missing observer stay outside this decision: they always release at once.
- **Options**: A: keep releasing on every failed read (safest; hidden icons flash back
  on each change). B: hold for up to 1 s: on a failed read while `ready` and not
  applying, freeze the divider at its last length, read again on the next change
  notification or after 1 s, and release if that read fails too. C: B, but hold only
  for the signature seen mid-change (the only fault is an element with an empty role;
  the rest of the tree parses and beret's item and divider are where they were); any
  other failure releases at once. D: parse tolerantly, skipping empty-role elements
  as if they weren't there (no hold, but the self-check accepts a partly unknown
  tree).
- **Trade-offs**: B and C can leave the divider at a stale length for up to 1 s, so a
  removed item can briefly push one shown icon into the overflow, or a new one stay
  hidden; nothing is lost and the next good read corrects it. C ties the hold to a
  27.3 quirk, so it lives in `ItemController` and is re-measured on each release. D
  weakens the self-check that guards constraint 1.
- **Recommendation**: C. It removes the flash for the one failure seen, keeps
  "release when in doubt" for everything else, and bounds the doubt to 1 s.
- **Status**: Decided 2026-12-27 (maintainer): C. Hold for up to 1 s only for the
  mid-change signatures; any other failure releases at once (T049, #20). Extended the
  same day (maintainer): the hold also covers an `AXApplication` element appearing in
  the tree while an app adds its items (seen for 0.19 s, and at launch, in spike #31's
  runs).

### D6: macOS betas before the first distributed release

- **Context**: SC-006 and SC-007 asked for results on the current macOS 27 beta before
  the alpha, and #11 re-runs Phase 0 on it.
- **Status**: Decided 2026-12-27 (maintainer): betas aren't covered until beret's first
  version is distributed. Until then, SC-006 and SC-007 are recorded on stable only;
  #11 and the beta parts of #29 wait for that release.

### D7: Noticing a lost permission without a notification

- **Context**: spike #13 found that `tccutil reset` posts no notification; beret
  noticed 20 s later, on its next refused read, so hidden items could stay hidden until
  the bar changed.
- **Options**: A: re-check the permission on events beret gets at no idle cost (another
  app becoming active, the screens waking, the session becoming active or unlocking,
  opening the panel). B: A plus a slow timer while something is hidden. C: rely on the
  next read.
- **Status**: Decided 2026-12-27 (maintainer): A, as recommended. Implemented in
  `TrustMonitor`.

## Approval

<!--
  Only the maintainer approves. Add a row only when the maintainer states the
  approval in the session, then update **Status** at the top
  (Draft → Accepted → Implemented). Accepting a spec doesn't authorize
  planning or implementation.
-->

| Date | Gate | Decision |
| --- | --- | --- |
| 2026-12-26 | Spec | Accepted by the maintainer, with D1–D4 as recommended |
| 2026-12-27 | Decision | D5 decided by the maintainer: C, as recommended |
| 2026-12-27 | Decision | D5 extended to the `AXApplication` signature; D6: betas wait for the first distributed release (maintainer) |
| 2026-12-27 | Decision | D7 decided by the maintainer: A, as recommended |
