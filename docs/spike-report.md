# beret Phase 0 spike report

Status: **complete for macOS 27.3 stable** (2026-12-26). Beta: **not tested**.
Tested on macOS 27.3 (26C62), notched MacBook, Apple silicon, built-in display only,
with the owner's real menu bar live. Prototype: `spike/` (Swift Package; throwaway).
No code was copied from any other project. Only Apple binaries' public metadata
(exported symbol names, entitlements) was inspected.

## Verdict

v1 is **feasible on 27.3 without private API**, with three limits the owner has now
ruled on (see "Owner decisions"):

1. **Hiding and reordering need a synthetic Cmd-drag**, which moves the cursor for about
   0.7 s per item moved (the cursor is put back afterwards). Allowed only during
   deliberate layout edits; research into a no-cursor move continues.
2. **Third-party right-click menus can't be opened through Accessibility.** Left-click
   actions, menus and popovers can, with zero cursor movement, and so can the
   right-click menus of Battery and Wi‑Fi. A simulated right-click becomes an opt-in.
3. **Hidden items live in Apple's native overflow** on a full bar, so its button
   appears. The owner doesn't accept it as-is; options are listed below.

Clock, Control Center and live-activity pills can't be hidden (platform limit).
Everything else passed or is untested for lack of hardware or a beta build.

## How the menu bar works on 27.3 (observed)

- **One owner.** `com.apple.MenuBarAgent` draws the whole status area in one window.
  Apps keep `NSStatusItem`s, but their status windows are local stand-ins with fake
  numbers (4294967296…). The per-item windows that older managers moved are gone.
- **One AX tree with every item.** MenuBarAgent's `AXWindows[0]` has one `AXGroup` per
  item; inside each is the app's own remote `AXButton` (its pid is the owning app).
  Apple items (`com.apple.menuextra.battery|wifi|user|focusmode|controlcenter|clock`)
  are `AXMenuBarItem`s inside `AXHostingView`s. The per-app `AXExtrasMenuBar` route
  misses overflowed items (`kAXErrorNoValue`) and takes 2–5 s because of unresponsive
  processes; MenuBarAgent's window takes 14–36 ms.
- **The notch doesn't hide items on 27.3.** The status area starts right of the notch
  (notch x 771.5–956.5 on a 1728-pt display; first item at about x 990). Items that don't
  fit collapse into the native overflow button (`menu-bar-overflow-indicator`, "Show
  Hidden Menu Bar Items"). Pressing it (AX) lays the hidden items out in the bar with
  real positions, mostly left of the notch, and the button becomes
  `menu-bar-overflow-indicator-expanded` ("Hide Menu Bar Items"). The 27.3 problem is
  "items stuck in the native overflow", not "items behind the notch".
- **Overflow test:** when collapsed, an item is overflowed if it lies left of the
  overflow button. (The app button's `AXParent == nil` heuristic isn't reliable.)
- **Live-activity pills and the camera/mic indicators** sit left of the overflow
  button, outside the item row (`AXLiveActivity`, e.g. `live-activity-pill-com.apple.VoiceMemos`;
  camera: `AXImage` id `video.fill`). System items come and go (Voice Memos pill, a
  Focus item appeared during the session) and push the leftmost app items into
  overflow. beret must react to width changes, not assume a fixed layout.
- **Positions live in MenuBarAgent.** It keys them as `status:<bundle id>::<autosaveName>`
  and `module:<Name>` in `com.apple.MenuBarAgent` › `TrailingItemPreferredPositions`, but
  keeps the live order in memory: writing that key (or an app's own `NSStatusItem
  Preferred Position`) had no effect while it ran. After Cmd-drags the new order
  survived the item's app relaunching, although the prefs file wasn't updated during
  the session.

## Recommended mechanism (`ItemController` for 27.3)

| Job | How | Measured |
| --- | --- | --- |
| Enumerate | AX on MenuBarAgent's window: wrapper `AXGroup` → app `AXButton` (pid → bundle id) | 14–36 ms per full scan |
| Watch | `AXObserver` on MenuBarAgent (app + window): `AXLayoutChanged`, `AXUIElementDestroyed`, then a coalesced rescan. Ignore `AXValueChanged` (~1 Hz). Plus NSWorkspace launch/quit | 0.0 % CPU, 0 idle wake-ups, ~2 ms CPU/min, 3.7 MB |
| Identity | bundle id + `AXIdentifier` if set, else ordinal among that app's buttons; `AXTitle` follows changing titles; `AXDescription` can be stale | Stable across relaunch (3-item test app) |
| Hidden section | beret owns a divider `NSStatusItem`. Everything left of it is pushed into the native overflow by growing its `length`; items to its right never move. If it grows past the free room, macOS overflows the divider itself, which keeps the same split | Hide/show one item of a multi-item app, live; released ~0.4 s after kill -9 |
| Move (hide, show, reorder) | Expand the native overflow (AXPress), Cmd-drag the item with CGEvents posted to the HID tap, collapse the overflow, restore the cursor and clear the Command flag. Drop on the right half of item X to land right of X | ~0.7 s per move, cursor visibly moves |
| Activate | `AXPress` on the app's button (call off the main thread: it blocks while a menu is open); `AXShowMenu` on Apple items that offer it | Test items 9–38 ms; Weather 52 ms; Apple items 39–169 ms; cursor never moved |
| Notch | `NSScreen.safeAreaInsets`, `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` | — |

### Private API dependence: none

The mechanism uses only public API (Accessibility, `NSStatusItem`, CGEvent). It does
depend on **undocumented structure**: the shape of MenuBarAgent's AX tree and the
identifiers `menu-bar-overflow-indicator[-expanded]` and `com.apple.menuextra.*`.
That's the part a macOS update can break; `ItemController` isolates it.

Private routes exist in `MenuBarClientCore.framework` but are closed to beret:

| MenuBarAgent service | Required entitlement | Offers |
| --- | --- | --- |
| `com.apple.MenuBarAgent.utilities` (`MBUtilities`) | `com.apple.private.menubar.utilities` | `listMenuBarItems`, `get/clearPreferredTrailingItemPositions` |
| `com.apple.MenuBarAgent.hide-attached-av-module` | `com.apple.private.menubar.can-hide-attached-av-module` | hide the camera/mic module |
| `com.apple.MenuBarAgent.menu-items` (`MBMenuBarItemManager`) | none exposed | an app's **own** items (AppKit's channel) |
| `TrackedApplicationsPreferences.isAllowed` | TCC-protected group container `com.apple.MenuBar` | per-app allow switch (grouped) |

`com.apple.private.*` entitlements can't be granted to Developer ID apps.

### Rejected mechanisms

- Writing `NSStatusItem VisibleCC <autosave>` = 0 into the target app's defaults: hides
  exactly one item, but only after that app relaunches. It isn't released if beret
  crashes and it changes the user's own removal setting.
- AX "Remove from Menu Bar" (custom action on Battery, Wi‑Fi, User, Focus): removes the
  item and changes Settings. Not a hide.
- AX `AXPosition`: not settable on wrapper or button; the wrapper's `AXPress` returns
  `kAXErrorActionUnsupported`.
- Cmd-drag posted with `postToPid` to MenuBarAgent (would avoid cursor movement): ignored.
- Writing `TrailingItemPreferredPositions`: ignored while MenuBarAgent runs (restarting
  MenuBarAgent wasn't tried).

## Must-pass results: macOS 27.3 stable (26C62)

| # | Test | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Enumerate, identity, position | **Pass** | Every item including overflowed ones, owner and frame; identity stable across relaunch for the multi-item test app. Caveat: many third-party buttons carry no identifier, so identity falls back to bundle id + ordinal |
| 2 | Hide/show any single item | **Pass with a conflict** (third-party); Apple items per table below | One item of the 3-item test app hidden and shown live while its sibling stayed shown. Each change needs a Cmd-drag (cursor ~0.7 s, allowed by the owner only during deliberate layout edits). Clock and Control Center can't be hidden (accepted platform limit) |
| 3 | Reorder + persistence | **Pass with the same conflict** | Two items of one app placed in reversed order; order kept after that app relaunched. Survives beret relaunch by construction (order lives in MenuBarAgent). Not tested: logout or MenuBarAgent restart |
| 4 | Activate without Screen Recording or cursor movement | **Partial** | Pass: left-click, menus, popovers, including overflowed and divider-hidden items; Apple panels and Battery/Wi‑Fi right-click menus. Fail: third-party right-click menus (only `AXPress` offered). "No native chevron" can't be arranged publicly |
| 5 | Camera/mic indicators stay visible | **Pass** | Indicators sit outside the item row; a divider of 60–700 pt, in overflow and as the leftmost visible item, never moved them. Hiding them needs a private entitlement |
| 6 | Recovery | **Partial** | Pass: divider-based hiding released ~0.4 s after kill -9 with no relaunch; MenuBarAgent prefs identical to the start apart from an analytics counter. **Fail mode found:** kill -9 mid-drag left the left button and Command held and the cursor displaced until another event released them. Not tested: permission revocation, failed update |
| 7 | Cost | **Pass (idle and menus); panel not built** | Idle numbers above. Menu open: third-party 9–52 ms, Apple 39–169 ms (all under 200 ms). Panel <100 ms and the typing/scroll baseline not measured |
| 8 | Upgrade | **Not run** | Plan below |

Beta (27.4 beta or later): **not tested**. The concept notes 27.4 removed Thaw's "Full"
hiding method; this mechanism must be re-run on every beta.

### Apple items (must-pass 2), macOS 27.3

Each item was Cmd-dragged left of beret's divider (into the hidden zone), checked, then
dragged back; after every item the full bar order was compared with the snapshot and
was identical. Mouse button and Command flag were checked after every drag.

| Apple item | Owner / AX id | Hide | Show (back in place) |
| --- | --- | --- | --- |
| Battery | MenuBarAgent `com.apple.menuextra.battery` | **Pass** | **Pass** |
| Wi‑Fi | `com.apple.menuextra.wifi` | **Pass** | **Pass** |
| Siri | systemuiserver, `AXButton` "Siri" | **Pass** | **Pass** |
| User (Fast User Switching) | `com.apple.menuextra.user` | **Pass** (hit-test at its spot returns the overflow button; gone from the visible list) | **Pass** |
| Focus | `com.apple.menuextra.focusmode` | **Pass** | **Pass** |
| systemuiserver extra (no label, `AXUnknown`; likely Time Machine) | systemuiserver | already hidden | **Pass** (shown, then returned to its hidden slot) |
| Control Center | `com.apple.menuextra.controlcenter` | **Fail**: drag ignored, order unchanged | — |
| Clock | `com.apple.menuextra.clock` | **Fail**: drag ignored, order unchanged | — |
| Live-activity pill ("System & App Protection Override") | `live-activity-pill-…AXVisualSupportAgent` | **Fail**: not draggable; it overlaps the expanded overflow, so the press grabbed a neighbouring third-party item (DisplayLink), which was put back | — |
| Camera/mic indicators | `video.fill`, Voice Memos pill | Not attempted (must stay visible; see 5) | — |
| Sound | not in the bar on this Mac | **Not tested** | — |
| Spotlight | not in the bar on this Mac | **Not tested** | — |

Clock and Control Center are the accepted platform limit: the layout editor marks them
as fixed and links to Settings › Menu Bar.

## The native overflow button (owner doesn't accept it as-is)

Owner decision: the native overflow button isn't acceptable as it is. Options, from
what the spike observed (no new experiments):

- **It appears only when items don't fit.** Its AX element exists only while some item
  overflows (it vanished when a 700-pt divider itself overflowed and nothing else did).
  If everything left of the divider fits, there's no button.
- **Keep it empty, make beret's panel the only way in.** Size the Hidden section so the
  divider plus the Shown items fit; hidden items then sit left of the divider but still
  inside the overflow. They're only removed from the bar if the divider is wide enough
  to push them out, which is exactly what brings the button back. On a full bar the
  button can't be avoided by public means: that's the cost of hiding.
- **Work with it.** beret can open and close it through AX with no cursor movement
  (`menu-bar-overflow-indicator[-expanded]`), so beret's panel and hotkey can drive it,
  and the panel can list exactly what the button would show, with Shown-but-overflowed
  items marked.
- **Make it rare.** The layout editor warns when Shown items don't fit, and beret reacts
  to system items appearing (pills, Focus), which push the leftmost items out.
- **Not possible publicly:** removing or restyling the button, or hiding items from it.
  MenuBarAgent's `setItems`/`setGloballyHidden` are private and only cover an app's own
  items.

## Risks

- **Cursor movement during moves** (~0.7 s per item). Mitigations to evaluate: batch
  moves, only on explicit layout edits, hide the cursor during the drag.
- **Stuck input after a crash mid-drag.** Run drags in a short-lived, separate helper
  process that always finishes with mouse-up and a cleared Command flag, plus a
  watchdog that releases the button and modifiers if the helper dies.
- **Mis-grab.** Items overlap in the collapsed overflow and live-activity pills overlap
  the expanded one; one test drag grabbed a neighbour. The drag tool now hit-tests the
  press point and aborts unless it hits the intended item's process. beret must do the
  same, and re-read the bar after each move.
- **A drag out of the bar removes an item** (macOS Cmd-drag semantics). Drops must stay
  inside the bar; validate the target before mouse-up.
- **Undocumented AX shape** of MenuBarAgent: any point release can change it. A
  self-test at launch should fall back to "show everything" if the tree looks different.
- **Dynamic system items** (pills, Focus) change the free width at any time; the
  divider's length must follow AX layout events.
- **Permission revoked while hiding:** AX calls fail but the divider is beret's own item
  and keeps hiding. beret must collapse the divider as soon as `AXIsProcessTrusted()`
  turns false (reasoned, not tested).

## Also record (27.3)

- **"Allow in the Menu Bar":** the owner found no such control in System Settings ›
  Menu Bar on 27.3. Apple's support docs describe it, and `TrackedApplicationsPreferences.isAllowed`
  exists in the private framework. Recorded as "not present in the 27.3 Settings UI";
  its effect on beret is untested.
- **Native overflow:** present whenever the bar is full; it can be opened and closed
  through AX with no cursor movement. New items land in it when the bar is full. Hidden
  items stay reachable through it, so beret's Hidden section isn't secret from the
  native chevron.
- **Menus of overflowed items** open under the bar next to the overflow area.
- Not tested: mixed displays and hot-plug; Spaces; full-screen apps; menu bar auto-hide;
  native overflow absent (bar never had free room during the spike).

## Rust core link cost

Swift-only agent vs the same agent calling a 1-function Rust `staticlib` (C ABI,
`opt-level="z"`, LTO), 10 alternating launches each, process start to
`applicationDidFinishLaunching`:

| Variant | Launch median | Phys footprint | RSS | Binary |
| --- | --- | --- | --- | --- |
| Swift only | ~65.5 ms | 11 MB | ~43.7 MB | 59 KB |
| Swift + Rust | ~64.0 ms | 11 MB | ~43.8 MB | 394 KB |

No measurable difference.

## Upgrade test plan (item 8)

1. On 27.3: save a layout (Hidden set + order, including two items of one app), export
   `com.apple.MenuBarAgent` and beret's store, record the AX snapshot.
2. Update in place to the next point release; log in; launch nothing else.
3. Check: the AX tree shape self-test; every saved item found by identity; layout
   reapplies (hide, show, reorder); panel activation of a Hidden and an overflowed
   item; MenuBarAgent prefs diff against the export.
4. Repeat on the current beta, recording each build separately. A missing mechanism is
   a failure escalated to the owner.

## Owner decisions (2026-12-26)

1. **Cursor movement:** allowed only during deliberate layout edits; keep researching a
   no-cursor move.
2. **Right-click:** left-click by default; simulated right-click is an opt-in setting.
3. **Native overflow button:** not accepted as-is; options above.
4. **Apple items:** tested; results above.

## Open questions

- A no-cursor move: `postToPid` to MenuBarAgent is ignored. Untried: other event
  targets, and whether MenuBarAgent reloads `TrailingItemPreferredPositions` after a
  restart or logout (would allow "write prefs, restart MenuBarAgent", but restarting it
  blinks the whole bar).
- Whether hidden items can be kept out of the native overflow at all on a full bar.

## Still untested

27.x beta; external and mixed displays, hot-plug; Spaces, full-screen apps, auto-hide;
Sound and Spotlight (not in the bar here); persistence across logout and MenuBarAgent restart; permission
revocation; failed update; the panel's open time and typing/scroll latency against a
baseline.

## Running the spike

```sh
cd spike
swift build -c release && ./make-apps.sh   # probe + three test apps in spike/apps
.build/release/probe list | agent | order | watch [--quiet] | press <AXIdentifier> | activate <id|title> <action> <toggle|esc>
.build/release/probe drag <test AXIdentifier> <x> <y> hid   # refuses non-test items
open -g --env BERET_SPIKE_LOG=$PWD/logs apps/BeretSpike-multi.app
.build/release/probe cmd multi visible|length|report|quit [item] [value]
```

Snapshots used to verify restoration: `spike/snapshots/`. Logs: `spike/logs/`. Both
list the owner's own menu bar, so they stay on the owner's Mac and aren't committed.
Private-framework export lists: `spike/notes/`.

## Owner decision on the overflow button (2026-12-26)

Minimise it: beret warns when the Shown icons won't fit, and its own panel does the
overflow button's job (opening and closing it without cursor movement where needed), so
the button is rarely seen and never needed. Removing it is not pursued for v1.

## Finding after Phase 0: macOS 27.3 renames beret's permission (2026-12-27)

Found while running the app itself (spec 001, T043); the spike's tools ran from a terminal
that already had the old Accessibility grant, so Phase 0 didn't see it.

- macOS 27.3 split the old Accessibility permission in two
  ([Apple, 16 Nov 2026](https://developer.apple.com/news/?id=oqng0zjk)). For an app
  **without** the assistive-technology entitlement (`com.apple.developer.assistive-technology`),
  `AXIsProcessTrustedWithOptions` now leads to **System & App Protection Override**: a
  full-screen warning that the app can read, change and export all your data, see
  everything you type, and control the Mac, with a per-item "Undo" list. Apps already
  granted before 27.3 keep their access.
- Apple encourages granting it only for specific apps, and shows a **menu bar
  transparency indicator** (a Live Activity with a count, or a small icon) whenever an
  app uses it to control another app.
- Observed on the maintainer's Mac: `universalAccessAuthWarn` logged `phase=notEntitled`
  for beret; after one dismissed prompt it logged `phase=recentlyDenied` and suppressed
  further prompts and the Settings entry (stored in `com.apple.universalaccess`
  › `axAuthWarnRecentlyDeniedApplications`, protected by Full Disk Access).
- Apple says the entitlement is for apps that "provide assistive technologies", and that
  details are still to come.

**Impact on beret, untested:** whether a per-app grant limited to MenuBarAgent (and the
apps whose items beret presses) is enough; whether reading the bar or `AXPress` shows the
transparency indicator in the menu bar beret manages; and whether Apple would grant beret
the entitlement. Escalated to the owner.

## Spike #31: System & App Protection Override on 27.3 (in progress)

**Full override (macOS 27.3, 26C62, 2026-12-27).** With the full override (as granted
for T043's first run, earlier that day), spec 001's live checks passed (T043): the self-check reads MenuBarAgent, the watcher
gets events, `AXPress` opens test items' menus and popovers with no pointer movement,
and the panel takes the keyboard without activating beret. The transparency indicator
wasn't looked for during those runs; it's recorded with the per-app cases below.

**The entitlement.** As of 2026-12-27 Apple has published no details beyond the
16 November post ("Additional entitlement details will be available soon"), so there is
nothing to request yet. Checked on Apple's developer news; recheck before each release.

**Per-app cases, first pass (maintainer, 2026-12-27).** Scope MenuBarAgent only: the
self-check passed. Scope MenuBarAgent plus BeretTestItems: passed. Watching, pressing,
the indicator and "Ask every time" weren't recorded for these runs; rerun each case
with `bash scripts/spike-31-case.sh <case>` to record them.

**Tooling.** `scripts/spike-31-case.sh <case>` measures one case after the scope is set
by hand (macOS doesn't let a script change it): it relaunches beret, records the
self-check, whether a new test item is noticed, whether a press from the panel opens a
test item, and every change to the bar's indicators with the step it followed
(`beret-diagnostics indicators --watch`). Reports go to `target/spike-31/`. A trial on
2026-12-27 (scope as left by the maintainer) passed all three checks.

**The indicator.** A live-activity pill, `live-activity-pill-com.apple.accessibility.AXVisualSupportAgent`,
was in the bar throughout the trial, including the 5 s while beret was quit, so it
wasn't caused by beret then. Another Accessibility client was active (this terminal's
scripting and the diagnostics watcher among them). Whether it's the transparency
indicator, and which apps it names, needs a look at the pill itself; record that in the
next case run.

**Per-app cases, measured (`scripts/spike-31-case.sh`, 2026-12-27, 22:05–22:07).** Scope
set by the maintainer before each run:

| Case | Self-check | Watching | Press from the panel |
| --- | --- | --- | --- |
| MenuBarAgent only | Passed | Yes | Opened a test item's menu |
| MenuBarAgent plus BeretTestItems | Passed | Yes | Opened a test item's menu |
| Ask every time | Passed | Yes | Opened a test item's menu |

- The `AXVisualSupportAgent` pill was in the bar from before each run to after it, and
  also while beret was quit; no indicator change followed any of beret's steps.
- Each run also showed the short-lived `AXApplication` element while the test items
  appeared (and once at launch); beret released and recovered within 0.2 s. D5's hold
  now covers it.
- Limits: beret can't confirm from its side which scope macOS applied, and the script
  can't see whether "Ask every time" showed a prompt; none of the script's steps was
  blocked.

**Reading.** Every status item, other apps' included, is an element of MenuBarAgent's
window, and `AXPress` acts on that element, so a grant limited to MenuBarAgent covers
reading, watching and pressing. Still unmeasured: posting CGEvents (the mover's
Cmd-drag, #14, and the opt-in right-click, #26), which may need more than a per-app
grant.

**Recommendation (for the maintainer).** Onboarding asks for System & App Protection
Override limited to MenuBarAgent, explains why in one sentence (beret only touches the
menu bar), and never asks for "all apps". Revisit once #14 shows what the mover needs,
and when Apple publishes the entitlement. Spec 001 and the onboarding change only after
the maintainer decides; mockups of the copy come with that change.

**Still open, with the maintainer at the Mac**: `AXShowMenu` on Battery and Wi-Fi
(they appear in the panel only when overflowed, and need a go-ahead), and which apps
the `AXVisualSupportAgent` pill names (click it during a run).

**Original procedure, kept for reruns** (beret's test items only; the Apple
items need the maintainer's go-ahead for that run):

1. In System Settings › Privacy & Security › System & App Protection Override, set
   beret to specific apps: MenuBarAgent only. Launch beret with
   `bash scripts/run-beret.sh` and record: self-check passed or failed (log), watcher
   events (add a test item: a `Read the bar` line within 1 s), and whether `AXPress` on
   a test item opens its menu with BeretTestItems not in beret's list.
2. Add BeretTestItems to beret's apps and repeat the press.
3. With the go-ahead, `AXShowMenu` on Battery and Wi-Fi from the panel (they belong to
   MenuBarAgent).
4. In each case, watch the menu bar for the transparency indicator (a Live Activity
   with a count, or an icon): does reading, watching, or pressing show it, and for how
   long.
5. Set beret to "Ask every time" and record what a read, a watch, and a press do.

## Spike #13: recovery gaps (in progress)

Measured with `scripts/spike-13-case.sh` (macOS 27.3, 26C62, 2026-12-27). beret doesn't
hide or move yet, so these measure detection and release; with the divider at zero the
release is beret's own `endSession`, which sets it to zero first.

**App bundle removed while running** (stands in for a failed or half-applied update):
the moment `~/Applications/beret.app` moved away, macOS refused beret's Accessibility
calls; beret logged "Accessibility access is off; showing everything" and ended its
session (every icon back), with no relaunch. It retried three times within a second and
then waited, as designed. After SIGTERM its items left the bar in 0.58 s. With the
bundle back, a relaunch passed the self-check. The rest of the bar was unchanged, and
MenuBarAgent's `TrailingItemPreferredPositions` kept the same fingerprint. Control run
with the bundle in place: a new test item was noticed (2 reads).

**Permission revoked** (`tccutil reset`, 22:20): beret didn't hear about it. It noticed
20.2 s later, only because a bar change made it read the bar and the read was refused;
then it ended its session (every icon back). No trust notification arrived. Today
nothing is hidden, so nothing was lost; with items hidden, they would stay hidden until
the bar next changes, which can be never. **Escalated** (#13: "any case where icons
don't come back is escalated before #20 is built"). Not yet measured: revoking by hand
in System Settings, which may post the notification `tccutil` doesn't.

Options for the maintainer (constraint 3 rules out a timer while idle):

- A: re-check trust (`AXIsProcessTrusted`, no Accessibility call) on events beret
  already receives or can receive at no idle cost: another app becoming active, the
  screen waking or unlocking, and opening the panel. Revoking in System Settings means
  leaving System Settings, which activates another app, so A catches it within moments;
  a revocation from a script is caught at the next app switch.
- B: A, plus a slow re-check (for example every 30 s) only while something is hidden.
  Bounded, but a timer.
- C: leave it to the next read (today's behaviour).
- Recommendation: A. It has no idle cost, and a person revoking the permission is
  almost always switching apps as they do it.
- **Decided 2026-12-27 (maintainer): A** (spec 001 D7), implemented in `TrustMonitor`
  with a unit test. To measure on the next `revoke` run.

Also found: after that revocation the running beret didn't bring back its welcome
window, so it never asked again and wasn't listed in System & App Protection Override.
Relaunching beret showed the window and asked. The refusal path now logs each decision
so the next run shows why. While the spike scripts launch beret from a terminal, macOS
attributes some of beret's permission checks to the terminal (Ghostty here), so its
grant can stand in for beret's: treat the per-app scope results of #31 with that
caveat, and launch beret from Finder for scope tests.

**MenuBarAgent restart** (22:23 and 22:58): the bar was readable again after 0.5–0.6 s,
with the same items, order and placement, and `TrailingItemPreferredPositions` kept the
same fingerprint. **beret stopped watching**: at 22:58, with permission, it logged
nothing after the restart and a new test item produced no read. It re-attached only on
NSWorkspace's launch and quit notifications, which macOS doesn't post for MenuBarAgent
(launchd restarts it). Everything stayed visible, but beret was blind to changes.
**Fixed** (reviewed in five rounds by GPT-6.2 Sol): `BarWatcher` follows MenuBarAgent's
process through the kernel's exit event (a `DispatchSourceProcess`), the
`runningApplications` list and every app launch or quit. When the process quits or is
replaced, beret shows everything quietly (no notice), re-attaches to the new process,
and runs its self-check; a bounded series of checks over about 16 s covers a relaunch
nobody reports and a new agent without its window yet, and only then shows the notice.
The list can briefly omit a running MenuBarAgent, so a quit counts only when the
process has exited. Measured after the fix: re-attached 0.27–0.64 s after the quit,
self-check passed, no notice; the bar readable again after 0.57–0.58 s with order,
placement and `TrailingItemPreferredPositions` unchanged. Covered by the Mac UI test
`testThePanelWorksAgainAfterMenuBarAgentRestarts` (`scripts/test-ui.sh
--with-menubaragent-restart`), which also checks that an item added after the restart
reaches the panel through the new observer.

**Logout:** not measured yet. The run's before and after were 10 s apart with no logout
in between (the session and beret's process continued). `logout-after` now refuses
unless the session really restarted.

**Still to run, with the maintainer** (reports in `target/spike-13/`):

- `logout-before`, a real logout and login, then `logout-after`.
- Revoke by hand in System Settings, watching beret's log, to see whether that path
  posts the notification.
- While items are hidden and while a move runs: waits for the divider (#20) and the
  mover (#21).
