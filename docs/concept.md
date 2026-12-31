# beret: concept

A free, open-source kafkade app for macOS 27 that keeps the menu bar icons you choose
in reach on a notched MacBook, and later turns the notch itself into a useful place.

Status: concept, 2026-12-26. Reviewed by GPT-6.2 Sol; the revision log is at the end.
Written under the working name "tray", which some passages below still mention.

## Fixed decisions (owner)

- Build our own app, which kafkade controls and can extend, rather than contribute
  to Thaw or Mantel.
- macOS 27 and later only. Apple silicon.
- Free forever and open source under **AGPL-3.0-only** with the kafkade names policy,
  like every kafkade app ([kafkade-core licensing](https://github.com/kafkade/kafkade-core/blob/main/docs/licensing.md),
  decided 2026-12-25). Money comes only from paid early access (insider builds).
- An icon manager first, built to grow into a menu bar and notch utility. Notch
  features belong in the same app (unlike Thaw, which sends users to the paid Droppy).
  The roadmap draws on Droppy's features ([getdroppy.app](https://getdroppy.app/features)).
- v1 must: reach icons the notch hides; choose exactly which icons are shown or hidden;
  keep working across macOS updates; low CPU, no lag, no cursor jumps; no Screen
  Recording permission.
- "Keeps working across macOS updates" means: it works on every macOS update we've
  tested, and if Apple changes the rules, it fails safe (every icon back, the user's
  settings untouched) and we fix it in an update, testing every beta to get ahead of
  the release.
- Apple items that macOS won't let any manager hide (if Phase 0 finds some) are an
  accepted platform limit; the app says so and links to Settings › Menu Bar.
- Manual profiles ship in v1.1, not v1.
- Working name. Name and icon follow kafkade's shared brand rules (lowercase, the
  ember dot, one tile colour). Icon concepts come after the name.

## The problem

On a notched MacBook the status-item area is split by the camera housing. Items that
don't fit slide behind the notch and can't be seen or clicked. macOS 27's Settings ›
Menu Bar decides which items may appear at all, and macOS 27 adds a double-arrow
overflow control, but neither lets you choose which items stay in reach when space
runs out.

## The market (verified 2026-12-26)

| App | Status on macOS 27 | Take | Avoid |
| --- | --- | --- | --- |
| Bartender 7 | Works; paid | Depth: sections, triggers, profiles, search | Price; sprawl into other apps' jobs; v6 used screenshots and caused lag, ghost clicks, cursor hijacking ([heise](https://www.heise.de/en/news/macOS-26-Lag-and-other-issues-with-menu-bar-tool-Bartender-6-11167978.html)) |
| Thaw 3.0.2 | Stable since 2026-12-23; GPL-3.0 | Layout editor with three sections, profiles previewed on your wallpaper, explains why macOS keeps an item in place | Upsells Droppy for notch features. macOS 27.4 removed its "Full" hiding method ([release notes](https://github.com/thaw-app/Thaw/releases/tag/3.0.2)) |
| Mantel 0.5 | Free, Apache-2.0 | Second bar beside the notch, search, per-icon hotkeys, "safe to quit" with settings backup | Tiny project; no notch features |
| Hidden Bar 1.14 | Active; MIT | Simple; hover to reveal | Feels gimmicky; no profiles; reports hiding refused on a 27.4 beta |
| Tuck | Paid, $4.99 | A compact searchable tray of tucked apps | Apps with several icons become one item |
| Vanilla | — | One click to reveal | Unpolished, thin |
| Ice | No macOS 27 release; GPL-3.0 | Pioneered the bar under the notch | Inactive |
| Ledge, Droppy, Cove | Notch apps | File shelf, Now Playing, live activities at the notch | Don't manage the menu bar (Cove only barely) |

**Positioning.** Menu bar managers and notch apps are separate products today; users
of Thaw are sent to Droppy for the notch. This app treats the menu bar and the notch
as one place: **"Everything at the top of your screen, in reach."** v1 earns trust as
an icon manager; the notch modules are the reason to stay. Polish, calm and being
free forever are the kafkade difference.

## How it works on macOS 27

macOS 27 draws the menu bar as one window instead of one window per status item, so
every older manager broke. Tools that recovered use the Accessibility permission (the
`AXExtrasMenuBar` of each running app) to find items, and some depend on private
frameworks. Known limits for all of them: some Apple items can't be hidden, and some
methods hide every item of a multi-item app together. Apple changed the rules again
in 27.4. The mechanism therefore sits behind one protocol (`ItemController`) so it can
be replaced without touching the rest of the app.

### Phase 0: feasibility spike (before product work)

Build a throwaway prototype and test it on the current stable 27.x and the current
beta, recording results for each separately.

**Must pass (all), or v1 doesn't start:**

1. Enumerate every status item: owning app, stable identity across relaunch (including
   apps with several items and changing titles), and on-screen position.
2. Hide and show any single third-party item independently, including one item of a
   multi-item app. Grouped or refused hiding is a failure, not a pass with a fallback.
   For each Apple item (clock, Control Center and its modules, Wi-Fi, Sound, Spotlight,
   Siri), record pass or fail explicitly. An Apple item we can't hide is an accepted
   platform limit (fixed decision); the app says so in the layout editor and links to
   Settings › Menu Bar, as Thaw does.
3. Reorder: move items to a requested order, including two items from the same app,
   verify the order in the real menu bar, and confirm it survives a relaunch of the
   apps and of this app.
4. Activate an item from the panel with **no Screen Recording, zero cursor movement,
   a full menu bar and no native chevron**: its menu, popover and right-click menu
   must open. Test both a Hidden item and a Shown item that has overflowed behind
   the notch.
5. The camera and microphone indicators always stay visible.
6. Recovery: interrupt hide, reorder and reveal with a force-quit, permission
   revocation and a failed update. Our hiding must release without a relaunch, and
   the user's Settings › Menu Bar choices must be untouched.
7. Cost: idle CPU about 0 %, no polling; event-driven through AX and NSWorkspace
   notifications. With a full bar: the panel opens in under 100 ms and an item's
   menu in under 200 ms, and scrolling, typing and pointer movement show no added
   latency against a baseline with the app quit.
8. Upgrade: save a layout, update macOS in place to the next point release and to
   the current beta. On each, the saved layout and the core controls (hide, show,
   reorder, panel activation) must still work. Fail-safe recovery is tested
   separately (item 6) and doesn't count as passing this one. If Apple removes the
   mechanism in a beta (as 27.4 did to Thaw's Full method), that's recorded as a
   failure and escalated to the owner.

**Also record:** "Allow in the Menu Bar" off (including for this
app); native overflow open, closed or absent; mixed displays and hot-plug; Spaces,
full-screen apps, menu bar auto-hide.

**Output:** a spike report naming the mechanism, every private API it depends on,
and which items it can't control. If a must-pass test fails, the report goes to the
owner with options; the fixed requirements are never narrowed quietly.

**No copied code** (owner's rule): we don't copy code from Thaw, Ice, Mantel, Hidden
Bar or any other project, even where the licence would allow it. We study how they
behave and write our own code with agents. Thaw's macOS 27 mechanism isn't open
anyway: it appears to live in a closed library, PlatformRuntimeKit, covered by a GPL
section 7 exception
([LICENSE-EXCEPTION](https://github.com/thaw-app/Thaw/blob/3.0.2/LICENSE-EXCEPTION)).

## Product

### v1: in reach

1. **Two sections, Shown and Hidden**, with per-item choice and ordering, edited by
   dragging in a layout editor that mirrors the bar, including items behind the notch.
2. **The panel.** A panel drops from beneath the notch (or the menu bar on notchless
   displays) with every item that isn't visible right now: the Hidden ones, plus any
   Shown item that has overflowed behind the notch (marked as such, and the layout
   editor warns when Shown no longer fits). Items appear as labelled proxies: the
   app's icon and name, or the item's real glyph only if that can be read without
   capture. Fully keyboard-accessible.
3. **Notch-aware** on every display.
4. **One hotkey** for the panel. Launch at login.
5. **Undo, reset to the macOS default, and recovery** as in Phase 0.

### v1.1: the first follow-up

Always Hidden section; hover to reveal; manual profiles (saved layouts you switch
between, the gap Hidden Bar leaves).

### v2

Search and per-icon hotkeys; rules (show an item when the battery is low, a VPN is
off, an app is running); automatic profiles per display or setup; spacing and
appearance; badges from hidden items.

### Later: the notch as a place

Inspired by Droppy, whose features are listed at
[getdroppy.app/features](https://getdroppy.app/features) (checked 2026-12-26). Each
feature is sorted by one rule from the Bartender lesson: **a module ships only if it's
about the top of the screen, doesn't do another kafkade app's job, keeps the privacy
promise, and costs nothing when off.** Every module is opt-in and asks for its own
permissions only when it's turned on.

**v3: the shelf.** The notch opens into a shelf (on hover, click or hotkey), the
home for everything below.

| Feature | Droppy's version | Ours |
| --- | --- | --- |
| Notch shelf | Hover the notch and it opens | The panel from v1 grows into the shelf: hidden menu bar items on one side, modules on the other |
| File tray | Drag files to the top of the screen; they wait there | Same: drop files on the notch, drag them out later. References, not copies, until the user asks |
| Now Playing | Cover art, waveform, controls | kora first, through its own local snapshot and playback commands. Other players need private MediaRemote, which macOS 15.4 restricted: spike first, with Screen Recording denied |
| System HUDs | Volume, brightness and keyboard backlight grow out of the notch | Replace the macOS pop-ups. Spike first (may need private API), and the native pop-ups must come back on quit or permission loss |
| Dynamic Island | A pill on notchless displays | The same shelf on external displays and notchless Macs |
| Look | Glass, highlight colour, shape | A few kafkade-calm styles, not a theme engine |

**v4: live at the notch.**

| Feature | Droppy's version | Ours |
| --- | --- | --- |
| Live activities | Downloads, timers, calls, AirPods slip in beside the notch | Only from sources with a supported API, listed per source after a spike (for example AirPods and Bluetooth battery, Focus changes). Anything that would need window scraping is left out |
| Agents | Claude Code / Codex tool calls in the notch | Coding agents' progress (Copilot CLI, Claude Code, Codex) through their opt-in local hooks, and Xcode builds through an explicit integration: fits the owner's daily work |
| Batteries | Mac, iPhone, AirPods, mouse rings | Low-battery cards at the notch; full view on the shelf |
| Clipboard history | Text, links, images, search | Local only and opt-in. Skips items marked concealed or transient before reading them, and lets you exclude apps. Warns that secrets copied without those marks can be kept. Pause, clear and auto-expiry |
| Transform | Compress, convert, zip dropped files | A few built-in actions on shelved files (zip, image convert, PDF combine) |
| Stay awake | Keep the Mac awake | A toggle on the shelf |
| Meetings | Mute, camera, end call | Only through public APIs; drop it if each app needs scraping |
| Per-app volume | A slider per app | Core Audio taps (public API); needs the System Audio Recording permission, not Screen Recording. Spike first; audio is processed live and never stored |

**Other kafkade apps at the notch (surface, don't duplicate).**

| Droppy feature | Whose job it is | What appears at the notch |
| --- | --- | --- |
| Pomodoro, focus timers | cork | cork's session as a live activity |
| Calendar, tasks, Things 3 | brega | brega's next task and today's capacity |
| CPU and RAM widget | kite | kite's companion's stats |
| Notes | none | Out: no notes in this app (owner's decision) |

How: each kafkade app publishes a small, versioned, local snapshot (XPC or a
user-scoped socket) that this app shows. No third-party plugin store; WidgetKit can't
be hosted by other apps. First test: kite's companion owns its own status item, and
this app manages it like any other; a snapshot interface only if wanted.

**Out of scope** (other apps' jobs, the Bartender lesson): app cleaner, calculator,
launcher, Dock previews, developer tools, stocks and sales, translation, text-selection
pill, screenshot and markup, magnifier, teleprompter, keyboard lock, product-key vault,
desktop pets, lid-fold animation. Text capture (OCR) is out because it needs Screen
Recording.

**Parked** (needs a server, a phone app or private API, and would break or strain the
privacy promise): Beam and phone sync, Droppy Cloud sharing, notifications in the
notch (no public API to read other apps' notifications), the Lock Screen. Phone sync
waits for kafkade-core's shared sync, which is paused. An MCP server so AI agents can
drive the shelf is parked until the shelf exists.

## Architecture

### Recommendation: a small Rust core with a native Swift layer

The family pattern (Rust core, SwiftUI through UniFFI: rook, brega, cork, kento,
kora) holds here, on cork's rule ([cork ADR 0003](https://github.com/kafkade/cork/blob/main/docs/adr/0003-rust-core-boundary.md)):
**the core must earn its place with logic that is easy to get wrong and worth testing
in isolation.** This app is mostly OS integration, so its core is small, but it has
real candidates:

| In Rust (`beret-core`: pure logic, no I/O) | In Swift only |
| --- | --- |
| Layout planning: current bar plus desired layout gives the smallest set of moves, and the plan to undo it. Swift re-reads the live bar before applying or undoing a plan | Accessibility reads and notifications, CGEvent, the hide mechanism (`ItemController`) |
| Item identity: matching an item across relaunches (bundle, title, position, multi-item apps) | NSStatusItem, the notch panel (non-activating NSPanel), notch geometry |
| Profiles and rules (v1.1, v2): conditions to the profile that applies | SwiftUI settings, Liquid Glass, Sparkle, login item |
| A separate storage crate (`beret-store`) on SQLite with `kafkade-store`'s migration runner: layouts, profiles, later clipboard history and the shelf. Kept out of `beret-core` so the core stays pure | Pasteboard, file drag and drop, Core Audio, Now Playing |
| The versioned snapshot protocol kafkade apps publish to the shelf, with compatibility fixtures. A new wire schema, not kite's internal replay format; kite (already Rust) implements it in its companion | XPC or socket transport for those snapshots |
| Coding-agent hook events: parsing and state | |

**Boundary rules (from cork):** Swift calls Rust off the main thread through one
serial actor; panics never cross the boundary; hot paths (AX events, pointer, panel
animation) never call Rust per event, only when the layout or state actually changes.
The spike's `ItemController` stays in Swift, where the macOS 27 work is.

**Encryption at rest:** all of this app's data is encrypted at rest, layouts
included (owner's decision, following kafkade-core's "always on in every app" rule).
`kafkade-store` only runs migrations today; the app adopts kafkade-core's encrypted
storage as it lands, and doesn't build its own encryption meanwhile. Until then,
only test data, per kafkade-core's rule.

**Cost:** a UniFFI build step and an xcframework, which the family already maintains;
crossing the boundary on rare layout changes costs nothing measurable. **Phase 0
check:** confirm the Rust library adds no measurable launch time or idle memory
against a Swift-only build of the prototype.

### GPUI: not for this app (studied 2026-12-26)

[GPUI](https://github.com/zed-industries/gpui) is Zed's GPU-accelerated Rust UI
framework: Apache-2.0, Metal on macOS, about 120 fps, AccessKit accessibility, and
the display link pauses when nothing changes. It's excellent for large, constantly
redrawn interfaces like an editor. It doesn't fit here, from reading its source
(main branch, 2026-12-26):

1. **No menu bar items.** GPUI has no NSStatusItem support, and the status item is
   this app's main surface.
2. **The panel is possible but unproven.** Its `PopUp` window is a non-activating
   NSPanel at the pop-up level, above the menu bar, so the basic primitive exists.
   Placing it under the notch, keeping the right app focused while its menu opens,
   and never covering the camera and microphone indicators are untested.
3. **It isn't built to live inside a Swift app on macOS.** Its macOS platform takes
   over the app delegate and runs AppKit's loop; `run_embedded` only helps on
   platforms that implement it (the web). Embedding would mean writing our own GPUI
   platform layer. In practice GPUI means the whole app in Rust, with Accessibility,
   CGEvent and status items written by hand through objc2. GPUI can host AppKit views
   inside its windows, not the other way round.
4. **No Liquid Glass.** Its blur is an older NSVisualEffectView material; macOS 27's
   look and SwiftUI's settings conventions would have to be imitated.
5. **Two moving targets.** GPUI is pre-1.0 with breaking changes and follows the
   latest stable Rust, on top of Apple changing the menu bar every few releases.
6. **Speed isn't the bottleneck we expect.** The panel shows a few dozen icons; the
   likely costs are Accessibility calls and event handling, which GPUI doesn't change.
   Not measured yet: Phase 0 profiles AX, rendering and idle memory separately, and
   only a rendering problem there would reopen this.

**Where GPUI could fit in kafkade:** a future desktop app with a large custom
interface that needs Windows or Linux too (kafkade-core keeps that path open), for
example a graphical kite. Revisit then; not for a macOS-only menu bar app.

### Other parts

- Parts in Swift: `MenuBarModel` (enumeration and change events), `ItemController`
  (the spike's mechanism, swappable), `NotchGeometry` (NSScreen safe-area and
  auxiliary areas), `PanelUI`.
- Distribution: Developer ID, notarized, Sparkle updates, Homebrew cask. Not the Mac
  App Store, because the cross-app and private-API backend can't pass review.
- Insider builds: a Sparkle beta channel. Paying buys signed early builds, not
  exclusive code: under the AGPL each build links its exact source at no extra
  charge, and redistribution isn't restricted (the names policy still applies to
  changed versions). Deferred until v1 ships; when built, gate both the feed and the
  downloads, keep tokens in the Keychain, and disclose the traffic. Insiders sign in
  only for the beta channel; the app itself has no account.

## Privacy promise (draft)

This app uses macOS Accessibility to find and arrange menu bar icons. It never
records your screen or reads window contents, has no account, and keeps your layouts
on your Mac. It contacts the network only to check for and download updates. Each
optional shelf module asks for its own permission only when you turn it on, and
anything it keeps (shelved files, clipboard history) stays on your Mac.

## Name

Rules: lowercase; a short coined word or an everyday-object metaphor (the owner likes
opal, jomo, brick, toggl); no obscure foreign words or English mashups; no collision
with a menu bar or notch app. The metaphor to reach for: small things kept in reach,
tucked under an edge.

Preliminary checks (app stores and the web, not trademark clearance):

| Name | Collision | Status |
| --- | --- | --- |
| tuck | Tuck, a paid macOS 27 menu bar organizer | out |
| valet | Valet, a menu bar manager on GitHub | out |
| lid | lid, a Mac menu bar utility | out |
| brim | two notch apps named Brim | out |
| ledge | Ledge, a Mac notch app | out |
| peg | Pegboard, a menu bar app | out |
| tray | tray.io mark; Tuck calls its panel a "tray" | weak, generic |
| hem | Hem, a free Mac Markdown editor | risky |
| pleat | Pleat, a Mac remote-desktop app | risky |
| sill | Sill (Mac streaming), Sill (work log) | risky |
| stow | Stow inventory app; GNU Stow | fair |
| eave | Eave, iOS lock-screen notes | fair |
| cubby | Cubby organizer app; a software mark filing | fair |

Naming round 1 (2026-12-26, research by GPT-6.2 Sol): the category is saturated.
These are already Mac menu bar, notch or shelf apps (fatal): eave, cubby, stow, loft,
visor, hatch, pocket, sash, roost, crest, fob, pouch, alcove, awning, caddy, tote,
crown, cleat, soffit, perch, cove, jut, kept, brink, tabby, halo, tassel, pin, clasp,
latch, lip. Serious: rail, rafter, valance, nub, atop, knot, hook, cloche.

Shortlist shown to the owner as rendered wordmarks
(session file `naming/round1.png`):

| Name | Meaning | Collisions | Spanish |
| --- | --- | --- | --- |
| cuff | the turned-back edge where things tuck in | minor: a dating app, a Wear OS player | fine |
| beret | a small cap that sits on top | minor: GitHub tools | boina, but understood |
| mitten | a soft pocket for little things | minor: a Mac drawing app, a savings app | fine |
| lufo | coined from loft: storage up high | none found | natural |
| ovelo | coined from overflow | minor: a subscription tracker | echoes velo (veil) |
| topu | coined from top | minor: a social video app | close to topo (mole) |
| nolu | coined from notch | minor: a pregnancy checklist | sounds like "no lo" |
| kebu | coined from keep | none found (incomplete) | may echo kebab |
| lappet | a small flap hanging from an edge | none found | obscure |

The owner kept **beret** and **mitten**, and ruled out names with a "k" (the
portfolio already leans on it). First icon sketches for both, shape only on graphite:
session file `naming/icons-r1/sheet.png`. The owner rejected that batch as too literal and ruled
out purple. Round 2 (drawn by Claude Opus 5.6) follows the owner's references: the Bob
Fosse aesthetic and the icons of Zed, Claude, Affinity, Monarch, Arc and Readwise, and
the Misen brand. Session files `naming/icons-r2/sheet.png` and `colour.png`; a new
velvet tile `#6B1B2D` is proposed.

**Chosen 2026-12-26 (pending clearance and round 3):** the name **beret**; the mark
**02 hat tip**, a half-disc tipped like Fosse's hat to uncover the dot; the tile
**velvet `#6B1B2D`**; **12 diamond ring** as the backup. The owner kept nine other
round 2 concepts for future apps; they're archived in kafkade's
private brand repository.

Name clearance for **beret** (2026-12-26, GPT-6.2 Sol, not legal advice): **caution,
keep it.** No Mac App Store app named beret; no Homebrew cask or formula (the token is
free); no live exact BERET mark in classes 9 or 42 at the USPTO or in WIPO's Madrid
system. Exact-name noise: a 2011 Mac puzzle game (Kiwisauce) and small GitHub repos.
`beret.app` is parked for sale; `getberet.app`, `beret.dev`, `useberet.com` and
`beretapp.com` look unregistered. Still to do: a manual EUIPO/TMview check, and
registering a domain. Fallbacks if blocked: bonnet, tuft, trilby.

Icon round 3 (Claude Opus 5.6): six hat tip refinements and three diamond rings, paper
and tints only on velvet; archived in kafkade's private brand repository.

**Chosen 2026-12-26: 2D arched brim** on velvet `#6B1B2D`, bright ember dot bare. The
brim arches over the dot it was covering: three frames of one tip, the hidden icon
brought into reach. Dark appearance: paper on night (16.7 : 1), the Fosse black and
white, which needs a recorded exception to the family's dark-glyph rule. Built on 2026-12-26 in `brand/` (assets, app icon layers, banner); velvet is
registered in kafkade's brand rules, with the dark-glyph exception and the
frames-of-one-shape rule. Since 2026-12-30 the mark is drawn in kafkade's private brand
repository and `brand/` holds only the shipped files, checked against
`brand/SHA256SUMS`.

Colour: purple is ruled out (owner). Velvet `#6B1B2D` is chosen, pending registry checks.

## Open questions for the owner

1. Before launch: a manual EUIPO/TMview check for BERET in classes 9 and 42, and
   registering a domain (`getberet.app` or `beret.dev`).

## Next steps (setup, agreed 2026-12-26)

Done: concept, PRODUCT.md, name and brand (`brand/`), velvet registered in
kafkade's brand rules, Phase 0 spike on 27.3 (`docs/spike-report.md`, prototype in `spike/`).

1. Done: this folder renamed from `tray/` to `beret/`.
2. Prepared, not applied: `repos/beret/` in `kafkade/github-infra` (labels, description,
   the "Alpha — v1: in reach" milestone). The owner runs `tofu apply` through `op run`,
   then `scripts/bootstrap.sh --repo beret`, then apply again (that root's README).
3. Done, not committed: the scaffold (README with the lockup, AGPL-3.0-only `LICENSE`,
   `TRADEMARKS.md`, CONTRIBUTING, SECURITY, AGENTS.md/CLAUDE.md, markdown lint,
   CHANGELOG, `.gitignore` keeping `spike/` sources as reference) and `git init`. The
   owner makes the first commit.
4. Done: Spec Kit 1.5.0 with the kafkade preset 1.2.1, the constitution, and the first
   spec, `specs/001-v1-in-reach/`, accepted 2026-12-26 with D1–D4 as recommended.
5. Brand rollout: tracked in kafkade/beret#4 (social preview, the brand rules, name
   clearance, the app-sites milestone, beret's tile on kafkade.com). The alpha roadmap
   is in [roadmap.md](roadmap.md).
6. Untested from Phase 0: panel and typing latency, macOS betas, an in-place upgrade with
   a saved layout, and a cursor-free way to reorder.

## Decisions log

2026-12-26: build our own app; AGPL-3.0-only with the names policy; manual profiles
in v1.1; unhideable Apple items accepted as a platform limit; "keeps working" means
tested updates plus a fix when Apple breaks it; Droppy's features join the roadmap.
Phase 0 spike on macOS 27.3 (`docs/spike-report.md`): buildable on public APIs only;
hiding and reordering need a simulated Cmd-drag. Owner's decisions: the cursor may move
only during deliberate layout edits (keep researching a no-cursor way); other apps'
right-click menus are opt-in (left-click by default); macOS's own overflow button is
minimised: beret warns when Shown icons won't fit and its
panel does the button's job, so it's rarely seen and never needed. Apple icons on 27.3:
Battery, Wi-Fi, Siri, User and Focus can be hidden; Clock, Control Center and the
live-activity pill can't (accepted platform limit). Every simulated drag must check it
is pressing the intended icon and release buttons and modifiers on any failure.
Later the same day: the name beret, the mark 2D arched brim on velvet, paper on night
in dark; no code copied from other projects; investigate a Rust core with
a Swift layer, and GPUI (see Architecture). No notes feature in this app. Encrypt all data at rest through kafkade-core.
Spec 001 accepted (2026-12-26): layout edits batch on Apply; when the bar drifts, beret
offers "Restore your layout" and moves nothing unasked; the panel opens from a hotkey
and beret's menu bar item (hover in v1.1); the alpha builds on test data and waits for
kafkade-core's encrypted storage.

## Revision log

Round 1 (GPT-6.2 Sol): corrected the macOS 27 premise and benchmarked Thaw 3.0.2,
not the alpha; made the no-capture panel and recovery release gates; trimmed v1;
sharpened positioning; flagged GPL-3.0 on Thaw and Ice; kept kite integration
concrete; removed names that collide with direct competitors.

Round 2 (GPT-6.2 Sol): made the Phase 0 must-pass list authoritative (grouped or
refused hiding fails; stable and beta recorded separately; full bar with no chevron;
camera and microphone indicators; fault-injected recovery); merged the revisions
into the body; added Mantel and Cove as benchmarks; disclosed downloads as well as
update checks. Verified by us: Thaw 3.0.2 release notes (27.4 removed Full hiding),
Mantel's features and Apache-2.0 licence, Cove's MIT licence, Tuck's product page.
Reported by the reviewer, not verified by us: Hidden Bar's private `MenuBarClientCore`
dependency.

Round 3 (GPT-6.2 Sol): Apple items get an explicit pass/fail and an owner decision
instead of an implicit exception; Shown items that overflow behind the notch now
appear in the panel; reordering became a must-pass test.

Round 4 (GPT-6.2 Sol): round 3 fixes confirmed; added an in-place macOS upgrade test
with a saved layout and concrete latency limits for "no lag".

Round 5 (GPT-6.2 Sol): fail-safe recovery no longer counts as passing the upgrade
test. The remaining tension, that no app can guarantee it survives every macOS
change, went to the owner, who accepted "tested updates, fixed when Apple breaks
it" (see Fixed decisions).

Round 6 (GPT-6.2 Sol, licence and Droppy roadmap): Now Playing no longer assumes
system-wide access (MediaRemote restricted since macOS 15.4); clipboard history no
longer promises to catch every password; the licence paragraph separates combining
from relicensing and flags kafkade-core's outside-code rule; live activities and
agents limited to supported sources; per-app volume uses Core Audio taps; system HUDs
must restore the native pop-ups; insider builds follow the AGPL's source terms.
Verified by us: Thaw's PlatformRuntimeKit exception, so its macOS 27 mechanism isn't
open source.

Round 7 (GPT-6.2 Sol, architecture): Rust core plus Swift confirmed as sensible with a
small, pure core. Corrected our GPUI reading: its `PopUp` window is a non-activating
NSPanel above the menu bar (verified at window.rs:1090 and :1368), so "no panel"
became "possible but unproven"; embedding is unsupported rather than impossible;
performance claims marked unmeasured. Storage moved to its own crate; kafkade-store
is migrations only today, so encryption at rest became an owner question; the kite
integration shares a new protocol, not kite's internals. No blocking issues.
