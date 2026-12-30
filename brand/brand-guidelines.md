# beret brand files

These are beret's name, mark, and icons. They're generated files: kafkade draws them in
its private brand repository and copies them here. Don't edit them in this repository;
CI checks every file against [`SHA256SUMS`](SHA256SUMS) and fails if one was changed by
hand. To change the mark, ask the maintainer.

## The files

| Path | Contents |
| --- | --- |
| `assets/beret-icon-{light,dark,tinted}.svg` | The app icon on its rounded tile, for documents and websites |
| `assets/beret-icon-dimensional.svg` | The app icon with a dimensional finish, for marketing only |
| `assets/beret-glyph.svg` | The single-colour mark |
| `assets/beret-wordmark.svg` | The wordmark |
| `assets/beret-lockup-horizontal-{paper,night,velvet}.svg` | Mark and wordmark side by side, for light, dark, and velvet backgrounds |
| `assets/beret-lockup-stacked-{paper,night}.svg` | Mark above wordmark, for light and dark backgrounds |
| `assets/app-icon/beret-appicon-{light,dark,tinted}-1024.{svg,png}` | The 1024 px full-bleed app icon masters, one per appearance; macOS applies the mask |
| `assets/app-icon/layers/` | The foreground layers (three hat frames and the dot) for Icon Composer |
| `social/banner-github-1280x640.{svg,png}` | The repository's social preview |
| `SHA256SUMS` | The hash of every file above |

## Using the logo

You may use the files unchanged to refer to beret: in articles, reviews, and links to the
project. Keep clear space around the mark of at least one dot diameter.

Don't:

- recolour the mark, the tile, or the dot, or put the mark on another app's tile;
- stretch, rotate, outline, or add shadows or other effects to any file;
- redraw or rearrange the mark, or move the dot;
- set the wordmark in another typeface or with capitals: the name is always **beret**;
- use the name or mark to suggest that kafkade made, checked, or supports something it
  didn't.

The name and marks aren't covered by the code licence. The
[names policy](../TRADEMARKS.md) says how they may be used.
