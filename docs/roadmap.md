# Roadmap

Stages come from [docs/concept.md](concept.md#product). Each stage is a GitHub
milestone with an ordered tracking issue, and each item below is one PR-sized issue.
GitHub is the source of truth for status; this file is a summary.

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

1. [#5](https://github.com/kafkade/beret/issues/5) Decide D1–D4 and accept spec 001.
   Planning starts only after this.
2. [#6](https://github.com/kafkade/beret/issues/6) CI: markdown lint and the `CI Pass`
   aggregate job, then the gate in github-infra.
3. [#7](https://github.com/kafkade/beret/issues/7) ADR: the macOS 27 menu bar mechanism
   (`ItemController`).
4. [#8](https://github.com/kafkade/beret/issues/8) ADR: the Rust core boundary and crate
   layout.
5. [#9](https://github.com/kafkade/beret/issues/9) Xcode project: a signed menu bar
   agent and Accessibility onboarding.
6. [#10](https://github.com/kafkade/beret/issues/10) Rust workspace, UniFFI bindings and
   the Swift package.

### Close the Phase 0 gaps (spikes)

1. [#11](https://github.com/kafkade/beret/issues/11) Re-run Phase 0 on the current
   macOS 27 beta.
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
   recorded, and Phase 0 re-run on stable and beta.

Outside the milestone: [#4](https://github.com/kafkade/beret/issues/4) the brand
rollout (social preview, kafkade/brand, name clearance, the website, the kafkade.com
tile).

## After alpha

No milestones yet. From [docs/concept.md](concept.md#product):

- **Distribution:** Sparkle updates and a Homebrew cask for builds that leave the Mac;
  insider builds later.
- **v1.1:** Always Hidden, hover to reveal, manual profiles.
- **v2:** search and per-icon hotkeys, rules, automatic profiles, spacing and
  appearance, badges.
- **v3 and v4:** the notch as a place: the shelf, file tray, Now Playing, live
  activities and coding-agent progress.
