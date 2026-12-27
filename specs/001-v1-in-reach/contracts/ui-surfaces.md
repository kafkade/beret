# Contract: user-facing surfaces

What the person can see and do in v1. Visual design comes from mockups the maintainer
approves (issues #2, #3, #23); this fixes behaviour, not looks.

## beret's menu bar item

Always visible, right of the divider. Click: opens the panel. Its menu (secondary click,
or the item's menu button in the panel): Open Panel (hotkey shown), Edit Layout…, Undo
Last Change, Restore Your Layout (only when the bar has drifted, D2), Reset to macOS
Default…, Settings…, About beret, Quit beret.

## The panel

- Opens beneath the notch, or beneath the menu bar on a notchless display, on the
  display with the pointer; never covers the camera and microphone indicators.
- Lists hidden items, then overflowed items, each with an icon, its app name, and a
  distinguishing title when an app has several; overflowed ones are marked.
- Empty state: "Everything is in the menu bar."
- Keyboard: ←/→ or ↑/↓ move, Return or Space activates, ⌥Return opens the secondary
  menu, Esc closes, the hotkey toggles. An outside click closes it.
  Every entry has a VoiceOver label (app name, title, "hidden" or "overflowed").
- Activation closes the panel and opens the item's menu; the pointer doesn't move.
- An item whose secondary menu needs a synthetic click shows that it needs the opt-in.

## The layout editor

- A window with two rows, Shown and Hidden, in the bar's order; drag within and between
  rows; keyboard alternatives (select, then move with ⌥ arrow keys or a "Move to
  Hidden/Shown" button).
- Fixed items are shown, not draggable, with "macOS keeps this item in place" and a link
  to System Settings › Menu Bar.
- New items are badged "New"; items of apps not running are dimmed and kept.
- A fit warning lists Shown items that won't fit beside the notch.
- **Apply** (D1) shows, once per edit: "beret will move the pointer briefly to arrange
  N icons. Don't use the mouse or keyboard until it's done." Then applies and reports
  success, or what it couldn't do.

## Notices (each shown once, calm, no repetition)

| When | Text (draft) |
| --- | --- |
| No Accessibility permission | Why beret needs Accessibility, that it never asks for Screen Recording, and a button to the right System Settings pane |
| Safe mode (FR-027) | "beret can't read this version of the menu bar yet, so it's showing every icon." Link to report |
| Permission lost | "beret lost its Accessibility permission, so every icon is back." |
| Drift (D2) | "Your menu bar changed. Restore your layout?" Restore / Keep this one |
| A move aborted | What was done, what wasn't, and that Undo is available |

## Settings

Hotkey (recorder), Launch at login, "Allow beret to right-click other apps' icons"
(off by default, explains the pointer moves briefly).

## First run

Permission explanation → self-check → hotkey suggestion to confirm (⌃⌘B, another, or
none) → launch at login choice (US4). Nothing is hidden or moved during first run, and no
hotkey is registered until confirmed. Development builds keep settings in memory only
(D4), so they ask for the hotkey again on each launch.
