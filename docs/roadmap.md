# Roadmap

Stages come from [docs/concept.md](concept.md#product). Each stage is a GitHub
milestone with an ordered tracking issue, and each item below is one PR-sized issue,
in the order to build it: risky platform behaviour first, then features, then proof.
GitHub is the source of truth for status; this file is a summary. ✓ marks done issues;
**spec** marks an issue that needs its own Spec Kit feature before it's built (label
`spec`). The whole alpha is spec 001. Each stage ends in a release (label `release` on
its tracking issue).

**North star:** everything at the top of your screen, in reach. v1 earns trust as a
menu bar manager (alpha, then 1.0 for everyone); v1.1 and v2 deepen it; v3 turns the
notch into a shelf, and v4 brings live information to it. Every notch module ships only
if it's about the top of the screen, doesn't do another kafkade app's job, keeps the
privacy promise, and costs nothing when off.

| Stage | Milestone | Tracking issue | Release when done |
| --- | --- | --- | --- |
| Alpha | Alpha — v1: in reach | [#30](https://github.com/kafkade/beret/issues/30) | the alpha, 0.x for the maintainer's Mac |
| 1.0 | 1.0 — public release | [#62](https://github.com/kafkade/beret/issues/62) | 1.0, the first public release |
| v1.1 | v1.1 — more control | [#63](https://github.com/kafkade/beret/issues/63) | yes |
| v2 | v2 — search and rules | [#64](https://github.com/kafkade/beret/issues/64) | yes |
| v3 | v3 — the shelf | [#65](https://github.com/kafkade/beret/issues/65) | yes |
| v4 | v4 — live at the notch | [#66](https://github.com/kafkade/beret/issues/66) | yes |

## Order of work

The ordered list of what to build, with priorities, is the GitHub issue
[Roadmap: from the alpha to the shelf (#69)](https://github.com/kafkade/beret/issues/69).
Its first item is always the latest session handoff issue (now
[#68](https://github.com/kafkade/beret/issues/68)): loose ends from the last session and a
prompt to start the next one. This file keeps the stages, their exits and the settled
decisions.

## Settled

Decisions the maintainer has made; details in [docs/concept.md](concept.md#decisions-log)
and the [spec 001 decisions](../specs/001-v1-in-reach/spec.md#decisions).

| Question | Decision |
| --- | --- |
| Platform | macOS 27 and later, Apple silicon only; no iPhone app |
| Permission | Accessibility only, never Screen Recording; the 27.3 flow is spike #31 |
| Pointer | Moves only during a layout edit the person applies, and is put back |
| Right-click on other apps' items | Opt-in, off by default; an item's own `AXShowMenu` needs no opt-in |
| macOS's overflow button | Minimised, not removed: a fit warning, and beret's panel does its job |
| Apple items macOS won't move | An accepted platform limit, marked fixed with a link to Settings |
| Layout edits (D1) | Batched and applied with Apply |
| Drift (D2) | Keep hiding; offer "Restore your layout"; never move unasked |
| Opening the panel (D3) | One hotkey confirmed at setup, and beret's own icon; hover is v1.1 |
| Storage (D4) | Encrypted through kafkade-core only; test data until it lands |
| Code | Swift app, small pure Rust core; no code copied from other projects |
| Licence | AGPL-3.0-only with the kafkade names policy |
| Distribution | Developer ID, notarised, Sparkle, Homebrew; not the Mac App Store |
| Work | Spec Kit with the kafkade preset; agents never commit |

## Alpha: v1: in reach

beret as the maintainer's daily menu bar manager on a notched Mac running macOS 27.
The order proves the risky menu bar behaviour before building on it, and recovery
ships in the same slice as hiding: nothing that hides or moves an item ships without
its way back.

[Milestone](https://github.com/kafkade/beret/milestone/1) · tracking issue
[#30](https://github.com/kafkade/beret/issues/30) · scope in
[spec 001](../specs/001-v1-in-reach/spec.md) (V1-1 to V1-5), gated by the Phase 0
must-pass tests (P0-1 to P0-8, [spike report](spike-report.md))

### Decide and set up

1. ✓ [#5](https://github.com/kafkade/beret/issues/5) Decide D1–D4 and accept spec 001.
   Planning starts only after this.
2. ✓ [#6](https://github.com/kafkade/beret/issues/6) CI: markdown lint and the `CI Pass`
   aggregate job, then the gate in github-infra.
3. ✓ [#7](https://github.com/kafkade/beret/issues/7) ADR: the macOS 27 menu bar mechanism
   (`ItemController`).
4. ✓ [#8](https://github.com/kafkade/beret/issues/8) ADR: the Rust core boundary and crate
   layout.
5. [#9](https://github.com/kafkade/beret/issues/9) Xcode project: a signed menu bar
   agent and Accessibility onboarding.
6. ✓ [#10](https://github.com/kafkade/beret/issues/10) Rust workspace, UniFFI bindings and
   the Swift package.

### Close the Phase 0 gaps (spikes)

1. [#11](https://github.com/kafkade/beret/issues/11) Re-run Phase 0 on the current
   macOS 27 beta: deferred until the first distributed release (spec 001 D6,
   2026-12-27).
2. [#12](https://github.com/kafkade/beret/issues/12) Displays, Spaces, full screen,
   auto-hide, Sound and Spotlight.
3. [#13](https://github.com/kafkade/beret/issues/13) Recovery gaps: permission loss, a
   failed update, logout.
4. [#14](https://github.com/kafkade/beret/issues/14) Moving an item without moving the
   pointer.
5. [#31](https://github.com/kafkade/beret/issues/31) macOS 27.3's System & App Protection
   Override: per-app grant, the menu bar indicator, and the assistive-technology
   entitlement.

### Reach

1. [#15](https://github.com/kafkade/beret/issues/15) `MenuBarModel`: find items, watch
   changes, launch self-check.
2. [#16](https://github.com/kafkade/beret/issues/16) Item identity across relaunches
   (core).
3. [#17](https://github.com/kafkade/beret/issues/17) `NotchGeometry` for every display.
4. [#18](https://github.com/kafkade/beret/issues/18) The panel: reach every item
   without moving the pointer.
5. [#19](https://github.com/kafkade/beret/issues/19) Hotkey, beret's menu bar item, and
   launch at login.
6. [#26](https://github.com/kafkade/beret/issues/26) Opt-in secondary click.

### Choose and recover

1. [#20](https://github.com/kafkade/beret/issues/20) The Hidden section, released
   safely on any failure.
2. [#21](https://github.com/kafkade/beret/issues/21) Safe mover: a hit-tested Cmd-drag
   that releases buttons and keys on any failure.
3. [#22](https://github.com/kafkade/beret/issues/22) Layout planning (core): the fewest
   moves and the plan to undo them.
4. [#23](https://github.com/kafkade/beret/issues/23) The layout editor.
5. [#24](https://github.com/kafkade/beret/issues/24) Undo, reset to the macOS default,
   and drift.
6. [#25](https://github.com/kafkade/beret/issues/25) The saved layout, encrypted at rest
   through kafkade-core. Real data waits for kafkade-core's encrypted storage.

### Brand

1. [#2](https://github.com/kafkade/beret/issues/2) Adopt the brand in the app.
2. [#3](https://github.com/kafkade/beret/issues/3) The menu bar item symbol.

### Prove it

1. [#27](https://github.com/kafkade/beret/issues/27) Idle cost, panel and menu latency,
   and the input baseline.
2. [#28](https://github.com/kafkade/beret/issues/28) In-place macOS upgrade with a saved
   layout (P0-8).
3. [#29](https://github.com/kafkade/beret/issues/29) Alpha sign-off: a week of daily use
   with no lost icon, stuck input or unexpected pointer movement, fault injection
   recorded, and Phase 0 re-run on stable (the beta after the first distributed
   release, spec 001 D6).

**Exit:** a week of daily use on the maintainer's notched Mac with no lost icon, stuck
input or unexpected pointer movement; fault injection recorded; Phase 0 re-run on the
current stable ([#29](https://github.com/kafkade/beret/issues/29)); betas from the first
distributed release on (spec 001 D6).

Outside the milestone: [#4](https://github.com/kafkade/beret/issues/4) the brand
rollout (social preview, the brand rules, name clearance, the website, the kafkade.com
tile).

## 1.0: public release

**Exit:** a stranger installs beret from the site or Homebrew on a fresh Mac, grants access following only beret's instructions, and updates through Sparkle.

v1 for everyone: signed, notarised and updatable, with the permission flow settled. No
new features beyond the alpha.

1. [#37](https://github.com/kafkade/beret/issues/37) **spec** · Settle the permission flow for macOS 27.3 (from [#31](https://github.com/kafkade/beret/issues/31)).
2. [#33](https://github.com/kafkade/beret/issues/33) **spec** · Developer ID signing and notarisation.
3. [#34](https://github.com/kafkade/beret/issues/34) **spec** · Sparkle updates, the only network use.
4. [#35](https://github.com/kafkade/beret/issues/35) Homebrew cask.
5. [#36](https://github.com/kafkade/beret/issues/36) beret.kafkade.com with the privacy notice (and the rest of [#4](https://github.com/kafkade/beret/issues/4)).

## v1.1: more control

**Exit:** Always Hidden, hover and profiles in daily use with no regression in the alpha's checks.

1. [#38](https://github.com/kafkade/beret/issues/38) **spec** · An Always Hidden section.
2. [#39](https://github.com/kafkade/beret/issues/39) Hover the notch to reveal.
3. [#40](https://github.com/kafkade/beret/issues/40) **spec** · Manual profiles.

## v2: search and rules

**Exit:** any item reachable by name or its own shortcut, and rules showing items within a second with no idle cost.

1. [#41](https://github.com/kafkade/beret/issues/41) Search.
2. [#42](https://github.com/kafkade/beret/issues/42) **spec** · Per-icon hotkeys.
3. [#43](https://github.com/kafkade/beret/issues/43) **spec** · Rules: show an item when a condition holds.
4. [#44](https://github.com/kafkade/beret/issues/44) **spec** · Automatic profiles per display or setup.
5. [#45](https://github.com/kafkade/beret/issues/45) Spacing and appearance.
6. [#46](https://github.com/kafkade/beret/issues/46) Badges from hidden items.

## v3: the shelf

**Exit:** the shelf in daily use with every module off costing nothing more than the v1 panel.

1. [#47](https://github.com/kafkade/beret/issues/47) **spec** · The shelf: the panel grows into the notch.
2. [#48](https://github.com/kafkade/beret/issues/48) **spec** · File tray.
3. [#51](https://github.com/kafkade/beret/issues/51) The shelf on notchless and external displays.
4. [#49](https://github.com/kafkade/beret/issues/49) Spike: Now Playing, kora first, others without private API.
5. [#50](https://github.com/kafkade/beret/issues/50) Spike: system HUDs from the notch.
6. [#52](https://github.com/kafkade/beret/issues/52) A few calm shelf styles.

## v4: live at the notch

**Exit:** each shipped module passes the module rule; every spike has a recorded outcome.

Ordered by fit with the owner's daily work, then by risk.

1. [#53](https://github.com/kafkade/beret/issues/53) Spike: live activity sources with a supported API.
2. [#54](https://github.com/kafkade/beret/issues/54) **spec** · Coding-agent progress at the notch.
3. [#55](https://github.com/kafkade/beret/issues/55) Batteries.
4. [#61](https://github.com/kafkade/beret/issues/61) **spec** · Other kafkade apps at the notch (cork, brega, kite).
5. [#56](https://github.com/kafkade/beret/issues/56) **spec** · Clipboard history, local and opt-in.
6. [#58](https://github.com/kafkade/beret/issues/58) Stay awake.
7. [#57](https://github.com/kafkade/beret/issues/57) Transform shelved files.
8. [#59](https://github.com/kafkade/beret/issues/59) Spike: meeting controls through public APIs.
9. [#60](https://github.com/kafkade/beret/issues/60) Spike: per-app volume with Core Audio taps.

## Parked

Not planned, because each needs a server, a phone app or private API and would break or
strain the privacy promise ([concept](concept.md#later-the-notch-as-a-place)): phone sync
and Beam (waits for kafkade-core's shared sync), cloud sharing, notifications in the
notch (no public API to read other apps' notifications), the Lock Screen, and an MCP
server for AI agents (until the shelf exists). Insider builds (a Sparkle beta channel)
come after 1.0 ships.

## Out of scope

Other apps' jobs, the Bartender lesson: app cleaner, calculator, launcher, Dock
previews, developer tools, stocks, translation, screenshots, OCR (needs Screen
Recording), notes, and the rest listed in the [concept](concept.md#later-the-notch-as-a-place).
