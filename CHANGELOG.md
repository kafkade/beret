# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Concept, product principles, and roadmap (2026-12-26).
- Phase 0 feasibility spike on macOS 27.3: report and throwaway prototype.
- The beret mark and brand assets: a beret tipped in three frames to uncover the ember
  dot, on velvet. Redrawn as cut paper on 2026-12-30, and used as the app's icon in
  light, dark, tinted and clear.
- AGPL-3.0-only licence and the names policy.
- Spec Kit with the kafkade preset, and the first spec, "v1: in reach" (accepted).
- The alpha roadmap (`docs/roadmap.md`) and its issues.
- The panel, in development: beret asks for Accessibility (never Screen Recording) and
  opens a panel beneath the notch, from a shortcut or its own icon, listing every menu
  bar icon that's out of reach; choosing one opens its menu without moving the pointer.
  Nothing is hidden or moved yet. Development builds ask for the shortcut on every
  launch until kafkade-core's encrypted storage exists.
- The panel's look: Hidden and Overflowed sections, the selected icon in velvet, an
  ember dot on icons behind the notch, and its keys along the bottom.

### Fixed

- beret recovers as soon as the menu bar can be read again, instead of waiting until
  its "can't read this menu bar" notice is dismissed; the notice now appears only if
  the problem persists, and closes itself on recovery.
- beret no longer falls back to showing everything when macOS shows the location arrow
  next to Control Center, or when it checks the bar at launch before macOS lists
  beret's own icon.
- The Settings window opens with its content, instead of as a bare title bar.
- VoiceOver reads each panel item as the arrow keys select it, and speaks the panel's
  notes.
- beret keeps watching the menu bar when macOS restarts it, showing every icon for the
  moment that takes, instead of stopping until it's relaunched.
- beret notices a lost permission when you switch apps, wake or unlock the Mac, or open
  the panel, even when macOS doesn't announce it, and shows every icon and asks again.
