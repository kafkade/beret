"""Generate the beret brand assets and the preview page.

Run from the repository root (see brand/brand-guidelines.md, "Regenerating"):

    python3 -m venv /tmp/beret-brand
    /tmp/beret-brand/bin/pip install -r brand/requirements.txt
    /tmp/beret-brand/bin/python brand/build.py

The shared tile, wordmark, lockups, app icons, banner, and preview come from the
kafkade_brand package (kafkade/brand); this file holds only beret's mark, colours, and copy.
Writes SVGs to brand/assets/ and brand/social/, brand/preview.html, and brand/fonts/.
"""
import pathlib

from kafkade_brand import App, C, TILE, build, circle_path

C = {**C, "velvet": "#6B1B2D", "velvetTop": "#7E2338", "velvetBottom": "#561522",
     "tintBack": "#A26161", "tintMid": "#C38C82"}

# The hat tip on the 1024 grid (see brand-guidelines.md, "The mark"). One hat shape, an
# arched brim under a soft crown, drawn three times about the same hinge: three frames of
# one tip. Round 3 of the explorations, variant 2D.
HAT = "M0,0 C0,-164.6 128.9,-298 288,-298 C447.1,-298 576,-164.6 576,0 Q288,-128 0,0 Z"
HINGE = (267.2, 690.5)       # the brim's left tip, where the hat is held
ANGLES = (-7, -20, -43)      # back to front: where the hat was, halfway, tipped
OPACITY = (0.36, 0.58, 1.0)  # paper over the tile: the earlier frames fade
ROUND = 20                   # a 20-unit stroke in the fill colour softens the corners
DX, DY, DOT = 575.7, 729.3, 104   # the dot the hat was covering, now in reach
DOT_PATH = circle_path(DX, DY, DOT)


def plane(angle, extra=""):
    x, y = HINGE
    return f'<g transform="translate({x} {y}) rotate({angle})"{extra}>{{}}</g>'


def hat(fill, angle):
    return plane(angle).format(
        f'<path d="{HAT}" fill="{fill}" stroke="{fill}" stroke-width="{ROUND}" '
        'stroke-linejoin="round"/>')


def glyph(ink, dot, ink_opacity=1.0, shadow=False):
    """One geometry for every appearance. The earlier frames are the ink at lower
    opacity, each masked by the frames in front so overlaps never darken."""
    f = ' filter="url(#lift)"' if shadow else ""
    masks = ""
    parts = []
    for i, (angle, op) in enumerate(zip(ANGLES, OPACITY)):
        front = ANGLES[i + 1:]
        if front:
            mid = f"beret-m{i}"
            masks += (f'<mask id="{mid}" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">'
                      '<rect width="1024" height="1024" fill="#fff"/>'
                      + "".join(hat("#000", a) for a in front) + "</mask>")
            parts.append(f'<g mask="url(#{mid})" opacity="{op * ink_opacity:.3f}">{hat(ink, angle)}</g>')
        else:
            parts.append(f'<g opacity="{op * ink_opacity:.3f}">{hat(ink, angle)}</g>')
    return (f'<defs>{masks}</defs><g{f}>' + "".join(parts)
            + f'<path d="{DOT_PATH}" fill="{dot}"/></g>')


CONSTRUCTION = f'''<svg viewBox="0 0 1024 1024" role="img" aria-label="Construction grid of the beret glyph">
        <path d="{TILE}" fill="{C["paper2"]}" stroke="{C["hair"]}" stroke-width="3"/>
        <g stroke="{C["ember"]}" stroke-width="2" stroke-dasharray="8 8" opacity=".7" fill="none">
          <line x1="0" y1="512" x2="1024" y2="512"/><line x1="512" y1="0" x2="512" y2="1024"/>
          <line x1="180" y1="180" x2="844" y2="180"/><line x1="180" y1="844" x2="844" y2="844"/>
          <circle cx="{HINGE[0]}" cy="{HINGE[1]}" r="14"/>
        </g>
        {glyph(C["ink2"], C["ember"])}
        <g font-family="IBM Plex Mono" font-size="26" fill="{C["muted"]}">
          <text x="{HINGE[0] - 20}" y="{HINGE[1] + 60}" text-anchor="middle">hinge</text>
          <text x="844" y="170" text-anchor="end">−7° · −20° · −43°</text>
          <text x="{DX + DOT + 24}" y="{DY + 9}">dot r {DOT}</text>
        </g>
      </svg>'''

RULES = "\n        ".join([
    "<li><b>The hat</b><span>One shape: a soft crown over an arched brim, the beret seen side-on. Its corners are softened by a 20-unit round join.</span></li>",
    "<li><b>The tip</b><span>The hat drawn three times about one hinge at the brim's left tip, at −7°, −20° and −43°: three frames of one gesture, the earlier two in paper at 36 % and 58 %. They're one colour at lower opacity, so every appearance stays one ink, and each frame is masked by the ones in front so overlaps never darken.</span></li>",
    "<li><b>The dot</b><span>The kafkade signature, sitting where the brim was: the icon the hat was covering, now in reach. Bright ember is 2.7 : 1 on velvet, so it sits bare in every appearance.</span></li>",
])

build(App(
    name="beret",
    root=pathlib.Path(__file__).parent,
    glyph=glyph,
    tile=C["velvet"],
    tile_light=C["paper"],
    tile_name="velvet",
    light=(C["paper"], C["emberDark"]),
    dimensional=(C["velvetTop"], C["velvetBottom"], "#2A0A12"),
    lockups=[
        ("horizontal-paper", "light", C["ink"], C["muted"], False),
        ("horizontal-night", "dark", C["paper"], "#878580", False),
        ("stacked-paper", "light", C["ink"], C["muted"], True),
        ("stacked-night", "dark", C["paper"], "#878580", True),
        ("horizontal-velvet", "light", C["paper"], "#D9A9A6", False),
    ],
    layers={
        "hat-back.svg": hat(C["tintBack"], ANGLES[0]),
        "hat-middle.svg": hat(C["tintMid"], ANGLES[1]),
        "hat-front.svg": hat(C["paper"], ANGLES[2]),
        "dot.svg": f'<path d="{DOT_PATH}" fill="{C["emberDark"]}"/>',
    },
    tinted_body=(
        "".join(f'<g opacity="{op * 0.82:.3f}">{hat("var(--tfg,#D6D4CC)", a)}</g>'.replace(
            'fill="var(--tfg,#D6D4CC)" stroke="var(--tfg,#D6D4CC)"',
            'style="fill:var(--tfg,#D6D4CC);stroke:var(--tfg,#D6D4CC)"')
            for a, op in zip(ANGLES, OPACITY))
        + f'<path d="{DOT_PATH}" style="fill:var(--tfg,#D6D4CC);filter:brightness(1.12)"/>'),
    swatches=[
        ("Velvet", C["velvet"], "Light tile. beret's own colour", "paper"),
        ("Paper", C["paper"], "The hat · ground · wordmark on dark", "ink"),
        ("Ember, bright", C["emberDark"], "The kafkade dot, bare on velvet and night", "paper"),
        ("Ember", C["ember"], "The dot in lockups on paper", "paper"),
        ("Night", C["night2"], "Dark tile", "paper"),
    ],
    tints=[("Graphite", "#D6D4CC", "#2B2A29"), ("Ember", "#E8857B", "#2E1513"),
           ("Blue", "#9BC1E8", "#111C2C"), ("Ochre", "#E8C25A", "#2A2108"), ("Olive", "#B5C46E", "#1E2602")],
    tagline="Everything at the top of your screen, in reach. Private, calm, and free.",
    ascender="b",
    descender="beret",
    hero="A tip of the hat. The mark is a beret tipped in three frames, the way a Fosse dancer tips a bowler, and under the brim the ember dot: the icon the hat was covering, now in reach.",
    hero_alt="beret app icon: a paper beret tipped in three fading frames, uncovering an ember dot, on a velvet tile",
    hero_shadow="rgba(107,27,45,.32)",
    clear_gradient=("#A26161", "#D14D41", "#561522"),
    appear_lead="One mark, four renderings. Light is the default: paper on velvet, with the earlier frames fading and a bare bright-ember dot. Dark turns the tile to night and keeps the hat in paper, black and white like a Fosse stage; the geometry never changes. Tinted is drawn by the system from luminance, so the dot stays the brightest element. Clear sits on the wallpaper as glass.",
    light_caption="velvet tile · paper glyph",
    dark_caption="night tile · paper glyph",
    sizes_lead="Three frames of one tip, and one dot. At 16 px the faintest frame melts into the tile and the mark becomes a hat and a dot, which still tells the story. Sizes in points, from the App Store down to the menu bar.",
    construction=CONSTRUCTION,
    rules=RULES,
    palette_lead="Taken from kafkade's Flexoki colours, plus velvet, beret's own: a Cabaret wine red. Paper on velvet reads at 11.2 : 1 and bright ember at 2.7 : 1, so the dot sits bare. Signal yellow is brega's, havana toku's, deep olive fond's, navy ldgr's, blue rook's, sumi kento's, stone cork's, deep teal kora's, and ember is kafkade's. In dark the hat stays paper, an agreed exception to the family's own-dark-glyph rule.",
))
