---
name: firefox
description: >-
  Use when editing this repository's Firefox theme or AutoConfig — userChrome.css,
  userContent.css, user.js, window.js, icons — or when the user mentions Firefox
  chrome styling, Firefox theme, Tab Stash styling, Stylus sidebar, Imagus
  theme, Firefox tabs, bookmarks toolbar or AutoConfig. Tridactyl and
  qutebrowser have their own skills.
---

# Firefox

The theme config lives in `~/.config/mozilla/firefox/personal.default/` and
`~/.config/firefox-autoconfig/`. Follow the `chezmoi` skill for source-state
rules; the user applies changes. `docs/software.org` documents the
human-facing configuration.

## Paths

- `~/.config/mozilla/firefox/personal.default/chrome/userChrome.css`
- `~/.config/mozilla/firefox/personal.default/chrome/userContent.css`
- `~/.config/mozilla/firefox/personal.default/user.js`
- `~/.config/firefox-autoconfig/window.js` (injected by `bootstrap.js`)
- `~/.config/firefox-autoconfig/icons/`
- `~/.config/imagus/config.json` (Imagus extension theme, imported in Imagus)
- `~/.config/qutebrowser/gruvbox.py` (palette source)

## Conventions

- Firefox chrome/shadow styles, about pages, Tridactyl theme and newtab carry
  copies of the qutebrowser palette; update all copies together when changing
  `gruvbox.py`. `#222222` and `#873600` are the agreed semantic additions;
  `#625b51` is the Tridactyl completion scrollbar blend.
- `window.js` depends on Firefox 161 internals: `tabContainer._lockTabSizing`,
  `SidebarController`, `InspectorUtils.getChildrenForNode`, and shadow-root
  `adoptedStyleSheets`. Re-test after Firefox updates and keep unload cleanup
  for observers, listeners and timers.
- Keep `--tab-max-width` a concrete length (currently `100vw`) and keep the
  short `max-width` transition in `--tab-width-transition`. Firefox removes a
  closing tab on the `max-width` `transitionend`; `max-width: none` or a
  missing transition leaves closing tabs in `gBrowser.tabs` for the 3-second
  fallback, and Tridactyl can fail with `Invalid tab ID` when switching tabs.
  The `_lockTabSizing` override prevents the middle-click close width gap.
- Stylus must stay unthemed: its sidebar is `options.html?sidebar` (and its
  config panel is `sidepanel.html`), with `<html id="stylus">`. Exclude
  `html#stylus` from the generic `moz-extension://` rules and global scrollbar
  rule in `userContent.css`, and skip `documentElement.id === "stylus"` in
  `window.js` sidebar shadow injection.
- Anonymous default `<tooltip default="true">` elements do not match the
  normal chrome selectors; `window.js` styles them inline through
  `InspectorUtils.getChildrenForNode`. Tooltip padding matches qutebrowser at
  `4px 6px` with Noto Sans 12px.
- Overlay scrollbar behavior depends on the prefs in `user.js`
  (`widget.gtk.overlay-scrollbars.enabled`, the always-visible overlay pref,
  and `widget.non-native-theme.gtk.scrollbar.thumb-size` stored as the string
  `"1.0"`). `#completions` uses `pointer-events: none` with interactive
  children to keep the Tridactyl 6px scrollbar from widening on hover.
- Tridactyl command-line helpers (`commandline-layout.js`,
  `open-completion.js`) depend on `#cmdline_iframe` and `#completions` hooks;
  see the `tridactyl` skill before changing those rules.
- Imagus is themed through `customCss`/`customCssOptions` inside
  `config.json`, not through Firefox CSS; the options page also needs its
  `userContent.css` exception. See [references/imagus.md](references/imagus.md)
  for the shadow-DOM split, user-origin override, and gallery layout invariant.

## Verification

- `node --check home/dot_config/firefox-autoconfig/window.js` and
  `prettier --check` on changed JS; `git diff --check`.
- Run `python3 scripts/check-skills.py` after editing this skill.
- See [references/testing.md](references/testing.md) for the full headless
  Firefox/Marionette harness, fixture generation and scenario recipes.
