# Product

<!-- impeccable:product-schema 1 -->

## Platform

macos

Native macOS 27 app (Apple silicon), built with SwiftUI and AppKit over a small Rust
core. No iPhone app.

## Users

People on a notched MacBook who run many menu bar apps, starting with the owner, a
developer who keeps many tools and coding agents running at once. When the menu bar
fills up, icons slide behind the notch and can't be seen or clicked.

## Product Purpose

Keep the menu bar icons you choose in reach on a notched MacBook, then grow into a
shelf at the notch (file tray, Now Playing, live activities, coding-agent progress).
Success: the owner never loses an icon behind the notch, and the app never causes
lag, cursor jumps or a broken menu bar.

## Positioning

Menu bar managers (Bartender, Thaw, Mantel, Hidden Bar) and notch apps (Droppy,
Ledge) are separate products today; this app treats the menu bar and the notch as one
place: "Everything at the top of your screen, in reach." Free forever, AGPL-3.0, no
account, and no Screen Recording permission.

## Operating Context

Glanced at and used in seconds, dozens of times a day: open the panel under the
notch, click a hidden icon, get back to work. Settings are visited rarely: arrange
icons, set a hotkey, later switch profiles. It runs all day at login and must cost
almost nothing while idle.

## Capabilities and Constraints

See `docs/concept.md` for scope, the Phase 0 feasibility spike, and the roadmap.

- macOS 27 and later only; Accessibility permission, never Screen Recording.
- Direct download (Developer ID, Sparkle), not the Mac App Store.
- All data encrypted at rest through kafkade-core.
- No code copied from other projects.
- No notes feature. No server, no account; paid insider builds only.
- Name: **beret** chosen 2026-12-26, pending a clearance check (working name
  "tray"). Names with a "k" are ruled out.

## Brand Commitments

- A kafkade app following kafkade's shared brand rules: name all lowercase
  everywhere; the endorsement "by kafkade"; the ember dot (`#AF3029`, `#D14D41` on
  dark) doing a job in the mark; one tile colour per app, never another app's; the
  superellipse tile on the 1024 grid.
- The mark is drawn in kafkade's private brand repository; `brand/` holds only the
  shipped files ([brand/brand-guidelines.md](brand/brand-guidelines.md)).
- Purple is ruled out for this app (owner, 2026-12-26).
- Owner's taste references, binding for the icon: the Bob Fosse aesthetic, and the
  app icons of Zed, Claude, Affinity, Monarch, Arc (The Browser Company) and Readwise,
  and the Misen cookware brand.

## Evidence on Hand

No users, testimonials or benchmarks yet; don't invent any. Research notes and
sources are in `docs/concept.md`.

## Product Principles

1. Never break the menu bar: when in doubt, give every icon back.
2. Calm and nearly invisible: zero idle cost, no cursor movement, no nagging.
3. One place for the top of the screen, without doing other apps' jobs.
4. Private by construction: no capture, no account, everything stays on the Mac.
