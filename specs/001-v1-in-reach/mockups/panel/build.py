"""Render the panel mockups for spec 001 T037.

Each option is drawn as HTML over the top of a 14-inch MacBook screen (a notch and a
full bar of made-up test apps, never a real menu bar) and screenshotted with headless
Chrome at 2x. Run from the repository root:

    python3 specs/001-v1-in-reach/mockups/panel/build.py

Writes one PNG per option next to this file: native and brand-accented, light and dark.
"""
import pathlib
import subprocess
import tempfile

OUT = pathlib.Path(__file__).resolve().parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

VELVET, VELVET_TOP, EMBER, PAPER, NIGHT = "#6B1B2D", "#7E2338", "#D14D41", "#FFFCF0", "#1C1B1A"

# Glyphs on a 24-unit grid, one 1.6 stroke, so every icon reads as one set.
G = {
    "gauge": '<path d="M4 16a8 8 0 1 1 16 0"/><path d="M12 16l4-5"/>',
    "lamp": '<path d="M9 18h6M10 21h4"/><path d="M12 3a6 6 0 0 0-3.5 10.9c.6.5 1 1.2 1 2V16h5v-.1c0-.8.4-1.5 1-2A6 6 0 0 0 12 3z"/>',
    "clip": '<rect x="6" y="5" width="12" height="16" rx="2"/><rect x="9" y="3" width="6" height="4" rx="1"/>',
    "relay": '<path d="M4 8h14M15 5l3 3-3 3M20 16H6M9 13l-3 3 3 3"/>',
    "shield": '<path d="M12 3l7 3v5c0 4.5-3 8-7 10-4-2-7-5.5-7-10V6z"/>',
    "timer": '<circle cx="12" cy="13" r="7"/><path d="M12 13V9M10 3h4"/>',
    "cloud": '<path d="M7 18h10a4 4 0 0 0 .5-7.97A6 6 0 0 0 6.1 9.2 4.5 4.5 0 0 0 7 18z"/>',
    "bolt": '<path d="M13 3L5 14h6l-1 7 8-11h-6z"/>',
    "wifi": '<path d="M3 9.5a13 13 0 0 1 18 0M6 13a8.5 8.5 0 0 1 12 0M9 16.5a4 4 0 0 1 6 0"/><circle cx="12" cy="19.5" r=".6"/>',
    "battery": '<rect x="2.5" y="7" width="17" height="10" rx="3"/><rect x="4.5" y="9" width="11" height="6" rx="1.5" fill="currentColor" stroke="none"/><path d="M21.5 10.5v3"/>',
    "cc": '<rect x="3" y="5" width="18" height="6" rx="3"/><circle cx="8" cy="8" r="1.4"/><rect x="3" y="13" width="18" height="6" rx="3"/><circle cx="16" cy="16" r="1.4"/>',
    # Placeholder for beret's own item until its symbol is designed (#3).
    "beret": '<path d="M5 15c0-5 3.2-8 7-8s7 3 7 8c-4-2-10-2-14 0z"/><circle cx="17.5" cy="18" r="1.6" fill="currentColor" stroke="none"/>',
}


def icon(name, size=16, extra=""):
    return (f'<svg class="g" width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" '
            f'stroke="currentColor" stroke-width="1.6" stroke-linecap="round" '
            f'stroke-linejoin="round"{extra}>{G[name]}</svg>')


# The made-up test apps: three hidden by beret, three behind the notch. Relay has two
# items, told apart by their titles.
HIDDEN = [("Tally", None, "gauge"), ("Lamp", None, "lamp"), ("Clip", None, "clip")]
OVERFLOWED = [("Relay", "Status", "relay"), ("Relay", "Queue", "relay"), ("Tunnel", None, "shield")]
SELECTED = 3  # Relay, Status: keyboard selection

CSS = """
* { box-sizing: border-box; margin: 0; }
body { font: 13px/1.25 -apple-system, BlinkMacSystemFont, sans-serif; background: #e9e7e2;
  color: #1d1d1f; -webkit-font-smoothing: antialiased; padding: 28px; width: fit-content; }
h1 { font-size: 20px; font-weight: 600; letter-spacing: -0.01em; margin-bottom: 4px; }
p.sub { color: #55524c; margin-bottom: 20px; max-width: 70ch; }
.grid { display: grid; grid-template-columns: repeat(2, 760px); gap: 22px 22px; }
.cap { font-size: 12px; color: #55524c; margin: 0 0 7px 2px; }
.cap b { color: #1d1d1f; font-weight: 600; }
.screen { position: relative; width: 760px; height: 336px; overflow: hidden; border-radius: 10px;
  box-shadow: 0 1px 2px rgba(0,0,0,.08), 0 8px 24px rgba(0,0,0,.08); }
.light .screen { background: radial-gradient(120% 90% at 30% 0%, #f4d9c7 0%, #d9c2cf 45%, #b9c3d8 100%); }
.dark .screen { background: radial-gradient(120% 90% at 30% 0%, #3b2a35 0%, #1f2230 55%, #12141c 100%); }
.bar { position: absolute; inset: 0 0 auto 0; height: 37px; display: flex; align-items: center;
  padding: 0 12px; font-size: 13px; }
.light .bar { color: #1d1d1f; background: rgba(255,255,255,.28); }
.dark .bar { color: #f5f5f7; background: rgba(0,0,0,.25); }
.menus { display: flex; gap: 18px; }
.menus b { font-weight: 700; }
.status { position: absolute; right: 12px; top: 0; height: 37px; display: flex; align-items: center; gap: 15px; }
.status .clock { font-variant-numeric: tabular-nums; }
.notch { position: absolute; top: 0; left: 282px; width: 196px; height: 37px; background: #000;
  border-radius: 0 0 14px 14px; }
.panel { position: absolute; top: 43px; left: 220px; width: 320px; padding: 6px; border-radius: 16px;
  backdrop-filter: blur(30px) saturate(180%); -webkit-backdrop-filter: blur(30px) saturate(180%); }
.light .panel { background: rgba(250,250,250,.80); color: #1d1d1f;
  box-shadow: 0 0 0 .5px rgba(0,0,0,.14), 0 12px 32px rgba(0,0,0,.20); }
.dark .panel { background: rgba(38,38,40,.80); color: #f5f5f7;
  box-shadow: 0 0 0 .5px rgba(255,255,255,.16), 0 12px 32px rgba(0,0,0,.45); }
.sec { font-size: 11px; font-weight: 600; padding: 6px 10px 3px; }
.light .sec { color: rgba(0,0,0,.50); } .dark .sec { color: rgba(255,255,255,.55); }
.row { display: flex; align-items: center; gap: 10px; height: 30px; padding: 0 10px; border-radius: 8px; }
.row .name { flex: 1; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.row .title { font-size: 12px; }
.light .row .title { color: rgba(0,0,0,.52); } .dark .row .title { color: rgba(255,255,255,.58); }
.tag { font-size: 11px; display: flex; align-items: center; gap: 5px; }
.light .tag { color: rgba(0,0,0,.50); } .dark .tag { color: rgba(255,255,255,.55); }
.dot { width: 6px; height: 6px; border-radius: 50%; }
.native .dot { background: currentColor; opacity: .45; } .brand .dot { background: """ + EMBER + """; }
.sel .dot { opacity: .8; }
.sel { color: #fff !important; }
.sel .title, .sel .tag { color: rgba(255,255,255,.80) !important; }
.native.light .sel { background: #0a6cff; } .native.dark .sel { background: #0a74ff; }
.brand.light .sel { background: """ + VELVET + """; color: """ + PAPER + """ !important; }
.brand.dark .sel { background: """ + VELVET_TOP + """; color: """ + PAPER + """ !important; }
.hint { font-size: 11px; padding: 6px 10px 4px; display: flex; gap: 14px; white-space: nowrap; }
.npanel .hint { color: rgba(255,255,255,.5) !important; }
.light .hint { color: rgba(0,0,0,.45); } .dark .hint { color: rgba(255,255,255,.5); }
.rule { height: 1px; margin: 4px 8px; }
.light .rule { background: rgba(0,0,0,.08); } .dark .rule { background: rgba(255,255,255,.10); }

/* Strip: a second row of the menu bar under the notch. */
.strip { width: auto; left: 50%; transform: translateX(-50%); padding: 5px 6px; display: flex; flex-direction: column; align-items: center; }
.icons { display: flex; align-items: center; gap: 2px; }
.ib { width: 34px; height: 28px; display: grid; place-items: center; border-radius: 7px; position: relative; }
.ib .dot { position: absolute; right: 5px; bottom: 4px; width: 5px; height: 5px; }
.vr { width: 1px; height: 18px; margin: 0 6px; }
.light .vr { background: rgba(0,0,0,.12); } .dark .vr { background: rgba(255,255,255,.14); }
.label { font-size: 12px; padding: 5px 4px 2px; white-space: nowrap; }
.label .title, .label .tag { display: inline; }
.light .label span.k { color: rgba(0,0,0,.5); } .dark .label span.k { color: rgba(255,255,255,.55); }

/* Grid: tiles with names. */
.tiles { display: grid; grid-template-columns: repeat(3, 1fr); gap: 4px; }
.tile { height: 62px; border-radius: 10px; display: flex; flex-direction: column; align-items: center;
  justify-content: center; gap: 5px; position: relative; text-align: center; }
.tile .n { font-size: 11.5px; line-height: 1.15; }
.tile .t { font-size: 10.5px; }
.light .tile .t { color: rgba(0,0,0,.5); } .dark .tile .t { color: rgba(255,255,255,.55); }
.tile .dot { position: absolute; top: 8px; right: 9px; }
.tile.sel .t { color: rgba(255,255,255,.8); }

/* Notch: black, flush with the notch, growing out of it. */
.npanel { position: absolute; top: 0; left: 210px; width: 340px; background: #000; color: #f5f5f7;
  border-radius: 0 0 24px 24px; padding: 40px 8px 8px; box-shadow: 0 14px 30px rgba(0,0,0,.30); }
.npanel::before, .npanel::after { content: ""; position: absolute; top: 0; width: 12px; height: 12px; }
.npanel::before { left: -12px; background: radial-gradient(circle at 0 100%, transparent 12px, #000 12.5px); }
.npanel::after { right: -12px; background: radial-gradient(circle at 100% 100%, transparent 12px, #000 12.5px); }
.npanel .sec, .npanel .tag, .npanel .title { color: rgba(255,255,255,.55) !important; }
.native .npanel .sel { background: rgba(255,255,255,.16); }
.brand .npanel .sel { background: """ + VELVET_TOP + """; }
.npanel .sel .title, .npanel .sel .tag { color: rgba(255,255,255,.8) !important; }
.empty { text-align: center; padding: 16px 10px 14px; }
.light .empty { color: rgba(0,0,0,.55); } .dark .empty { color: rgba(255,255,255,.6); }
.npanel .empty { color: rgba(255,255,255,.6); }
"""


def bar(theme):
    menus = ('<div class="menus"><span>\uf8ff</span><b>TextEdit</b><span>File</span><span>Edit</span>'
             '<span>Format</span><span>View</span><span>Window</span><span>Help</span></div>')
    status = "".join(icon(n) for n in ("timer", "cloud", "bolt", "beret", "battery", "wifi", "cc"))
    return (f'<div class="bar">{menus}<div class="status">{status}'
            '<span class="clock">Sun 27 Dec 11:41</span></div></div><div class="notch"></div>')


def tag(brand):
    return '<span class="dot"></span>' if brand else ""


def entries():
    for i, (n, t, g) in enumerate(HIDDEN + OVERFLOWED):
        yield i, n, t, g, i >= len(HIDDEN)


def rows(brand):
    out, current = [], None
    for i, n, t, g, over in entries():
        if over != current:
            current = over
            out.append(f'<div class="sec">{"Overflowed" if over else "Hidden"}</div>')
        title = f'<span class="title"> · {t}</span>' if t else ""
        out.append(f'<div class="row{" sel" if i == SELECTED else ""}">{icon(g)}'
                   f'<span class="name">{n}{title}</span>{tag(brand) if over else ""}</div>')
    return "".join(out)


def hint():
    return ('<div class="rule"></div><div class="hint"><span>↑↓ choose</span><span>⏎ open</span>'
            '<span>⌥⏎ menu</span><span>esc close</span></div>')


def list_panel(brand, empty=False):
    body = '<div class="empty">Everything is in the menu bar.</div>' if empty else rows(brand) + hint()
    return f'<div class="panel">{body}</div>'


def strip_panel(brand):
    icons = []
    for i, n, t, g, over in entries():
        if i == len(HIDDEN):
            icons.append('<div class="vr"></div>')
        d = '<span class="dot"></span>' if over else ""
        icons.append(f'<div class="ib{" sel" if i == SELECTED else ""}">{icon(g, 17)}{d}</div>')
    _, n, t, _, over = list(entries())[SELECTED]
    label = (f'<div class="label">{n}<span class="k"> · {t}</span>'
             f'<span class="k"> — {"overflowed" if over else "hidden"}</span></div>')
    return f'<div class="panel strip"><div class="icons">{"".join(icons)}</div>{label}</div>'


def grid_panel(brand):
    tiles = []
    for i, n, t, g, over in entries():
        d = '<span class="dot"></span>' if over else ""
        sub = t or ""
        tiles.append(f'<div class="tile{" sel" if i == SELECTED else ""}">{d}{icon(g, 20)}'
                     f'<div class="n">{n}</div>{f"<div class=t>{sub}</div>" if sub else ""}</div>')
    note = ('<div class="hint" style="justify-content:center">'
            + '<span class="tag"><span class="dot"></span>overflowed</span></div>')
    return (f'<div class="panel" style="width:300px;left:230px"><div class="tiles">{"".join(tiles)}</div>'
            f'<div class="rule"></div>{note}</div>')


def notch_panel(brand, empty=False):
    body = '<div class="empty">Everything is in the menu bar.</div>' if empty else rows(brand) + hint()
    return f'<div class="npanel">{body}</div>'


def cell(theme, brand, panel, caption):
    kind = "brand" if brand else "native"
    return (f'<div class="{theme} {kind}"><div class="cap"><b>{caption}</b> · '
            f'{"brand accent" if brand else "native"}, {theme}</div>'
            f'<div class="screen">{bar(theme)}{panel}</div></div>')


def sheet(title, sub, make, caption):
    cells = "".join(cell(th, br, make(br), caption)
                    for br in (False, True) for th in ("light", "dark"))
    return (f'<!doctype html><meta charset="utf-8"><style>{CSS}</style>'
            f'<h1>{title}</h1><p class="sub">{sub}</p><div class="grid">{cells}</div>')


OPTIONS = {
    "panel-a-list": ("A · List", "A menu-like list under the notch: hidden items, then overflowed ones, "
                     "each with its icon, app name and title. Closest to a macOS menu; reads fastest by name.",
                     list_panel),
    "panel-b-strip": ("B · Strip", "A second row of the menu bar under the notch: icons only, the selected "
                      "item named below. Smallest and most bar-like; names appear only on selection.",
                      strip_panel),
    "panel-c-grid": ("C · Grid", "Tiles with the icon and the app name. Bigger targets; takes more room "
                     "and loses the bar's order at a glance.",
                     grid_panel),
    "panel-d-notch": ("D · From the notch", "The list in black, flush with the notch, as if the notch "
                      "opened. Same in light and dark; points toward the v3 shelf. Wider than the notch, so it covers "
                      "the bar beside it while open, and must leave the camera and microphone indicators clear.",
                      notch_panel),
}


def empty_sheet():
    cells = "".join(cell(th, False, list_panel(False, True), "A · List, empty") for th in ("light", "dark"))
    cells += "".join(cell(th, True, notch_panel(True, True), "D · From the notch, empty") for th in ("light", "dark"))
    return (f'<!doctype html><meta charset="utf-8"><style>{CSS}</style><h1>Empty state</h1>'
            '<p class="sub">Nothing hidden and nothing behind the notch.</p>'
            f'<div class="grid">{cells}</div>')


def shoot(html, name):
    with tempfile.TemporaryDirectory() as tmp:
        page = pathlib.Path(tmp) / "page.html"
        page.write_text(html, encoding="utf-8")
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                        "--force-device-scale-factor=2", "--window-size=1600,900",
                        f"--screenshot={OUT / (name + '.png')}", page.as_uri()],
                       check=True, capture_output=True)


if __name__ == "__main__":
    for name, (title, sub, make) in OPTIONS.items():
        shoot(sheet(title, sub, make, title), name)
    shoot(empty_sheet(), "panel-empty")
    print("wrote", ", ".join(sorted(p.name for p in OUT.glob("*.png"))))
