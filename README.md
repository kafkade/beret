<!-- markdownlint-disable MD033 MD041 -->
<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="brand/assets/beret-lockup-horizontal-night.svg">
    <img alt="beret" src="brand/assets/beret-lockup-horizontal-paper.svg" width="300">
  </picture>
</h1>
<!-- markdownlint-enable MD033 MD041 -->

> beret — menu bar organizer for macOS. Everything at the top of your screen, in
> reach. Free, open source, and private, by kafkade.

**Status: concept.** There is no app to install yet. The Phase 0 feasibility spike
passed on macOS 27.3 ([report](docs/spike-report.md)); the first version is specified
in [specs/001-v1-in-reach](specs/001-v1-in-reach/spec.md).

## What it will do

On a notched MacBook, menu bar icons that don't fit disappear behind the notch or
into macOS's overflow. beret keeps the ones you choose in reach.

- **Shown and Hidden:** choose exactly which icons stay in the bar, and their order,
  by dragging them in a layout editor that mirrors the bar.
- **The panel:** a panel drops from beneath the notch with every icon that isn't
  visible right now. Click one and its menu opens, with no cursor jump.
- **One hotkey,** launch at login, and undo and reset to the macOS default.
- **Fails safe:** if anything goes wrong, every icon comes back and your macOS menu bar
  settings stay untouched.

Later, the notch itself becomes a shelf: a file tray, Now Playing, and live activities
such as coding-agent progress. See the roadmap in [docs/concept.md](docs/concept.md#product).

## Privacy

beret uses macOS Accessibility to find and arrange menu bar icons. It never asks for
Screen Recording, never reads window contents, has no account, and keeps your layouts
on your Mac, encrypted. It contacts the network only to check for and download updates.

## Requirements

macOS 27 or later on Apple silicon. beret will be distributed directly (Developer ID,
notarised, with Sparkle updates), not through the Mac App Store.

## Documents

| Document | What it covers |
| --- | --- |
| [PRODUCT.md](PRODUCT.md) | Users, purpose, positioning, principles |
| [docs/concept.md](docs/concept.md) | Decisions, market, how it works on macOS 27, roadmap, architecture |
| [docs/spike-report.md](docs/spike-report.md) | Phase 0 feasibility results on macOS 27.3 |
| [docs/roadmap.md](docs/roadmap.md) | The alpha's issues in order, and what comes after |
| [docs/adr/](docs/adr/) | Architecture decisions |
| [docs/ci-self-hosted-mac.md](docs/ci-self-hosted-mac.md) | CI's Apple job on the maintainer's Mac |
| [specs/](specs/) | Spec Kit features, starting with v1 |
| [brand/brand-guidelines.md](brand/brand-guidelines.md) | The mark, colour, and assets |
| [AGENTS.md](AGENTS.md) | How AI agents work in this repository |

## License

[AGPL-3.0-only](LICENSE). Anyone who distributes a changed version must offer its
source. The names and logos aren't part of the licence; see
[TRADEMARKS.md](TRADEMARKS.md).

## Acknowledgments

The brand fonts in `brand/fonts/`, IBM Plex and Space Grotesk, are under the SIL Open
Font License 1.1.

---

_Built by [kafkade](https://github.com/kafkade)._
