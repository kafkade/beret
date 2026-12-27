# beret — Brand Guidelines

beret is a kafkade app. It shares the kafkade app system with its siblings
[brega](https://github.com/kafkade/brega/blob/main/brand/brand-guidelines.md),
[toku](https://github.com/kafkade/toku/blob/main/brand/brand-guidelines.md),
[fond](https://github.com/kafkade/fond/blob/main/brand/brand-guidelines.md),
[ldgr](https://github.com/kafkade/ldgr/blob/main/brand/brand-guidelines.md),
[rook](https://github.com/kafkade/rook/blob/main/brand/brand-guidelines.md),
[kento](https://github.com/kafkade/kento/blob/main/brand/brand-guidelines.md),
[cork](https://github.com/kafkade/cork/blob/main/brand/brand-guidelines.md), and
[kora](https://github.com/kafkade/kora/blob/main/brand/brand-guidelines.md): the Flexoki
palette, Space Grotesk and IBM Plex, a mark on the rounded tile, and the ember dot as the
family signature. Each app owns one colour; beret's is velvet.

Open [preview.html](preview.html) in a browser to see every variation side by side. The
concept rounds that led here are archived in
[kafkade/brand](https://github.com/kafkade/brand/tree/main/explorations/beret).

## The mark

A tip of the hat. A beret, tipped in three frames the way a Fosse dancer tips a bowler,
and under the brim the ember dot: the menu bar icon the hat was covering, now in reach.

- **The hat** is one shape: a soft crown over an arched brim, the beret seen side-on,
  576 wide and 298 tall, its corners softened by a 20-unit round join.
- **The tip** draws the hat three times about one hinge at the brim's left tip
  (267.2, 690.5), at −7°, −20° and −43°: three frames of one gesture. The earlier two
  are the glyph colour at 36 % and 58 % opacity, so every appearance stays one ink; each
  frame is masked by the frames in front, so overlaps never darken.
- **The dot** (radius 104) sits at (575.7, 729.3), where the brim was. Bright ember is
  2.7 : 1 on velvet, so it sits bare, with no paper seat.
- The mark comes from round 3 of the explorations (variant 2D, "arched brim"). The
  arched brim is what makes it a tip rather than a pie chart: the hat visibly covered
  the dot.

## Name

- Always lowercase: **beret**, including the wordmark, the app's display name, and the
  start of a sentence.
- The endorsement line is **by kafkade**, set in IBM Plex Mono.
- On the web and in the README, pair it with what it is: "beret — menu bar organizer
  for macOS". A 2011 Mac puzzle game shares the name.

## Colour

| Name | Hex | Role |
| --- | --- | --- |
| Velvet | `#6B1B2D` | Light tile. beret's own colour, a Cabaret wine red. |
| Paper | `#FFFCF0` | The hat, on velvet and on night; wordmark on dark. |
| Ember, bright | `#D14D41` | The dot, bare on velvet and on night. |
| Ember | `#AF3029` | The dot in lockups on paper. |
| Night | `#1C1B1A` | Dark tile; wordmark on light backgrounds. |

Paper on velvet is 11.2 : 1; bright ember on velvet is 2.7 : 1 (ember would be 1.8 : 1,
so the light icon uses the bright ember). Velvet's nearest sibling is toku's havana
(OKLab ΔE 10.7, about twice the distance between toku and kento). Ember's hue is only
16° from velvet's, so the dot stands out by lightness, not hue.

**Dark appearance: paper on night (16.7 : 1).** The family rule gives each app its own
dark glyph colour; beret keeps paper, black and white like a Fosse stage, as an agreed
exception recorded in the
[app system](https://github.com/kafkade/brand/blob/main/docs/app-system.md). Figures come
from `tools/contrast.py`; every app's tile colour and measured contrast are in the
[colour registry](https://github.com/kafkade/brand/blob/main/docs/colour-registry.md).

## Typography

- **Wordmark:** Space Grotesk SemiBold, tracking −0.02em, outlined in the SVGs so it
  renders without the font installed.
- **Display:** Space Grotesk. **Body:** IBM Plex Sans. **Labels and code:** IBM Plex Mono.
- In the app, use the platform system fonts for interface text and keep the brand faces
  for marketing surfaces.

## Variations

| Use | File |
| --- | --- |
| App icon, light (default) | `assets/beret-icon-light.svg` |
| App icon, dark | `assets/beret-icon-dark.svg` |
| App icon, tinted | `assets/beret-icon-tinted.svg` |
| App icon, dimensional finish (marketing only) | `assets/beret-icon-dimensional.svg` |
| Single-colour glyph (templates, favicons on busy backgrounds) | `assets/beret-glyph.svg` |
| Wordmark only | `assets/beret-wordmark.svg` |
| Horizontal lockup, light / dark backgrounds | `assets/beret-lockup-horizontal-paper.svg`, `assets/beret-lockup-horizontal-night.svg` |
| Horizontal lockup, on velvet | `assets/beret-lockup-horizontal-velvet.svg` |
| Stacked lockup, light / dark | `assets/beret-lockup-stacked-paper.svg`, `assets/beret-lockup-stacked-night.svg` |
| GitHub social preview | `social/banner-github-1280x640.png` (upload in repository settings) |

`beret-icon-*.svg` include the rounded tile and are for documents, websites, and
presentations. Use the full-bleed sources below for the real app icon.

The menu bar item is a separate, template-style symbol designed with the app; it isn't
the app icon shrunk.

## App icon

`assets/app-icon/` holds full-bleed squares with no rounded corners and no transparency;
macOS applies the mask:

- `beret-appicon-{light,dark,tinted}-1024.svg` and `.png`: one 1024×1024 image per
  appearance.
- `layers/hat-back.svg`, `layers/hat-middle.svg`, `layers/hat-front.svg` and
  `layers/dot.svg`: separate foreground layers for Icon Composer (`.icon`), with velvet
  `#6B1B2D` as the background fill. The back and middle frames are drawn as opaque tints
  (`#A26161`, `#C38C82`) so the layers stack cleanly. Let the system add the Liquid
  Glass highlights; don't bake shadows or gradients into the layers.

## Clear space and minimum size

- Keep at least one dot diameter clear around the icon and around any lockup.
- The icon holds down to 16 px, where the faintest frame melts into the tile and the
  mark reads as a hat and a dot. Below 24 px in a lockup, drop "by kafkade".

## Don't

- Straighten the brim: straight edges meeting at the hinge read as a pie chart.
- Draw the frames at full opacity, or let their overlaps darken.
- Move the dot onto the hat or out from under the brim; it is what the hat uncovered.
- Add black as a third colour in the light appearance.
- Put the dot on a paper seat on velvet; it doesn't need one.
- Recolour the dot.
- Use another app's tile: brega's yellow, toku's havana, fond's olive, ldgr's navy,
  rook's blue, kento's sumi, cork's stone or kora's teal.
- Set the wordmark in another typeface, in capitals, or with a capital B.
- Stretch, rotate, outline, or add effects to any asset.

## Rollout

Still to do: the app icon (Icon Composer `.icon` from `layers/`) when the Xcode project
exists, the lowercase display name, the repository and its social preview, the website in
[kafkade/app-sites](https://github.com/kafkade/app-sites), and a domain. Rules shared by
every kafkade app live in [kafkade/brand](https://github.com/kafkade/brand).

## Regenerating

Every SVG, `preview.html`, and `fonts/` are generated by [build.py](build.py). It holds
beret's mark, colours, and copy; the tile, wordmark, lockups, app icons, banner, and
preview come from the shared
[`kafkade_brand`](https://github.com/kafkade/brand/tree/main/kafkade_brand) generator,
pinned by commit in `requirements.txt`. Edit `build.py` rather than the outputs, then run
from the repository root:

```sh
python3 -m venv /tmp/beret-brand
/tmp/beret-brand/bin/pip install -r brand/requirements.txt
/tmp/beret-brand/bin/python brand/build.py
```

Export the PNGs from the SVGs at their native size with `rsvg-convert` (librsvg):

```sh
cd brand
for m in light dark tinted; do
  rsvg-convert -w 1024 -h 1024 -b "#000000" \
    "assets/app-icon/beret-appicon-$m-1024.svg" -o "assets/app-icon/beret-appicon-$m-1024.png"
done
rsvg-convert -w 1280 -h 640 social/banner-github-1280x640.svg -o social/banner-github-1280x640.png
```

Check each PNG has no alpha channel (`sips -g hasAlpha <file>`) before adding it to an
asset catalog.
