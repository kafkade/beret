# Panel mockups (T037)

Options for the panel's look. **Chosen 2026-12-27 by the maintainer: A with the brand
accent.** D looked good, but the notch is kept for what the roadmap puts there later (the
v3 shelf), so v1 doesn't use it. Behaviour is fixed by
[contracts/ui-surfaces.md](../../contracts/ui-surfaces.md) ("The panel"); these change
only the look. Each sheet shows the option native and with beret's brand accent, in light
and dark, under the notch of a 14-inch MacBook with a full bar of made-up test apps
(Tally, Lamp, Clip, Relay with two items, Tunnel), never a real menu bar.

| Option | Sheet | In short |
| --- | --- | --- |
| A · List | [panel-a-list.png](panel-a-list.png) | A menu-like list, Hidden then Overflowed; reads fastest by name |
| B · Strip | [panel-b-strip.png](panel-b-strip.png) | A second row of icons under the notch; names only on selection |
| C · Grid | [panel-c-grid.png](panel-c-grid.png) | Tiles with icon and name; bigger targets, loses the bar's order |
| D · From the notch | [panel-d-notch.png](panel-d-notch.png) | The list in black, flush with the notch; covers the bar beside it |

[panel-empty.png](panel-empty.png) shows the empty state for A and D.

- **Native** uses the system accent for the selection and marks overflowed items with
  the section header (A, D) or a neutral dot (B, C).
- **Brand accent** uses velvet `#6B1B2D` (`#7E2338` in dark) for the selection and the
  ember dot `#D14D41` for overflowed items: the icon the hat was covering, now in reach.
  Paper on velvet is 11.2 : 1.
- The icons are stand-ins; the panel shows each item's own icon (FR-010). The hat in the
  bar stands in for beret's item until its symbol is designed (#3).

**Recommendation (accepted):** A with the brand accent. It is the fastest to scan by name, behaves
like a macOS menu, and keeps the brand to the selection and one dot. D is the most
distinctive, but it covers the bar beside the notch and must keep the camera and
microphone indicators clear; it fits the v3 shelf better than v1.

Regenerate with `python3 specs/001-v1-in-reach/mockups/panel/build.py` (Google Chrome,
headless).
