# Waybar

Waybar lives at `~/.config/waybar/`: `config.jsonc` (JSONC with comments and a
`$schema` header), `style.css`, `themes/`, `modules/` and `scripts/`.

## Groups and drawers

- `modules-left`, `modules-center` and `modules-right` list module names; every
  `custom/<name>` needs a matching `custom/<name>` configuration block.
- In `modules-right`, set `"transition-left-to-right": false` on drawer groups.
  The revealer is then packed before the leader, so the visual order is
  `[drawer children][leader]`. For the tray, children
  `["custom/tray-icon", "tray"]` render tray icons left of the arrow; keep the
  arrow pointing left.
- Hover backgrounds for expanded groups must target labels or drawer children
  (for example `box#group.expanded label`,
  `box#tray-collapsible.expanded #tray`), not only the leader; otherwise the
  background does not span the whole group.
- In `modules-left`, the default direction puts drawer children after the
  leader.
- Custom `format`/`tooltip-format`: `{}` is equivalent to `{text}` and cannot
  be combined with other placeholders such as `{icon}`.
- Built-in modules with an instance suffix `module#name` use CSS
  `#module.name` (for example `wireplumber#source` -> `#wireplumber.source`).
- `states` entries activate at value `>=` threshold, except battery and
  wireplumber which use `<=`; `format-<state>` overrides the base `format`.

## Markup and tooltips

- Waybar renders tooltips as Pango markup; JSON `tooltip` fields and
  `tooltip-format` accept `<b>`, `<span foreground="...">` and similar tags.
- Custom module JSON `text` also accepts Pango markup because `escape`
  defaults to false; use spans for mixed colors such as dim brackets around
  the layout state letter.
- Escape dynamic values: `@html` in jq and `html.escape`/`escape` in Python.
  Keep attribute quoting consistent across scripts.
- Palette: labels `#83a598`, success `#b8bb26`, warning `#fabd2f`, error
  `#fb4934`, script `#8ec07c`, attention `#fe8019`, dim `#928374`.
- Validate markup with `Pango.parse_markup(markup, -1, "\0")` from PyGObject.

## Clicks and terminal windows

- `on-click` and `on-click-right` execute through `/bin/sh -c`, so shell
  syntax and quoting work.
- The session exports `LESS='-i -M -F'`; `less` exits immediately when output
  fits one screen. When a Waybar click launches `chezmoi diff` (delta pager)
  in `footclient`, guard it with
  `footclient env 'DELTA_PAGER=less -R -+F' chezmoi diff`; the same pattern is
  used by `singboxctl` and `dnscryptctl` menu diffs. Without it, the terminal
  window closes immediately for short diffs.
- `footclient` closes its window when the command exits; keep a pager or wait
  alive for interactive output.

## Icons and 24px slots

- Bar font is `monospace` (Maple Mono NF) at 13px. Nerd Font glyphs share a
  600 upm advance (7.8px at 13px), but their ink bounds differ.
- Build single-glyph 24x24 slots with `min-height: 24px` and per-glyph optical
  `padding-left`/`padding-right`, not `width`.
- Mixed MDI/Font Awesome/Octicon icons are intentional; MDI glyphs are often
  smaller in ink area than Font Awesome in this font. Before replacing icons,
  compare glyph bounding boxes and ink centers with `fontTools.ttLib.TTFont` on
  `/usr/share/fonts/MapleMono-NF/MapleMono-NF-Regular.ttf` (or
  `/usr/share/fonts/TTF/SymbolsNerdFont-Regular.ttf` for `md-*`/`fa-*` glyph
  names), then rebalance slot padding.
- Session lock and auto-hide lock serve different purposes; keep distinct
  glyphs when both are shown.

## Layout and repaint

- Keep every module inside its parent allocation. Negative horizontal margins
  or offsets can paint a border or glyph outside the container, where GTK
  excludes it from the Wayland damage region; the text updates while that
  strip stays stale. Adjust container padding instead (for example zero the
  outer horizontal padding of `.modules-left` or `.modules-right` when its
  edge tile is flush against the screen edge).
- Keep state color changes out of transitions. Use
  `transition-property: background-color` when only hover backgrounds should
  animate, so state text or indicator colors change immediately.
- If only one part of a module fails to repaint, check the damage rectangles
  with `WAYLAND_DEBUG=client` on an isolated headless Wayland compositor
  before changing colors.

## Verification

- Validate JSONC syntax without `jq` (it rejects comments):
  `prettier ~/.config/waybar/config.jsonc >/dev/null` parses the file without
  enforcing repository formatting.
- Validate CSS headlessly by concatenating the theme and `style.css` without
  the `@import` line and loading it into `Gtk.CssProvider.load_from_data`.
- Run script and config tests:
  `python3 -m unittest discover -s scripts/tests -p 'test_*.py'` from the
  repository root, plus `ruff`, `shfmt` and `shellcheck` for touched files.
