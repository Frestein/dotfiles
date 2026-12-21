---
name: tridactyl
description: >-
  Use when editing this repository's Tridactyl configuration — tridactylrc,
  searchengines.tmpl, themes — adding binds, quickmarks or search engines for
  Tridactyl in Firefox, or when the user mentions tridactylrc or Tridactyl.
  Qutebrowser has its own skill.
---

# Tridactyl

The config lives in `~/.config/tridactyl/`. Follow the `chezmoi` skill for
source-state rules; the user applies changes. Tridactyl is the Firefox
counterpart of qutebrowser and shares its search engine data with it.

## Paths

- `~/.config/tridactyl/tridactylrc` (watched)
- `~/.config/tridactyl/searchengines` (generated)
- `~/.config/tridactyl/themes/gruvbox-dark.css`
- `~/.config/tridactyl/commandline-layout.js`
- `~/.config/tridactyl/open-completion.js`
- `~/.config/tridactyl/delete-completion.js`
- `~/.config/tridactyl/gopass.js`
- `~/.config/tridactyl/newtab.html`, `newtab.css`, `newtab.js`
- `home/dot_config/tridactyl/.dir-locals.el` (Emacs imenu only)

Never edit the generated `searchengines` target. Change the YAML data instead.
`chezmoi-watcher.service` re-adds `tridactylrc` to the source state after a
browser-side change; the agent must not re-add it itself.

## tridactylrc conventions

- The syntax is vimrc-like: one command per line, `"` starts a comment.
  Common forms are `set <option> <value>`, `bind <keys> <command...>`,
  `unbind <keys>`, `quickmark <key> <url>`, `colors <theme>` and
  `source <file>`.
- Current global settings include `colors gruvbox-dark`,
  `set modeindicatormodes.normal false`, `set keyboardlayoutbase qwerty`,
  `set keyboardlayoutforce true`, `set smoothscroll true` and an
  `editorcmd` based on `emacsclient`.
- Unbind a default before rebinding the same key chain. Some binds are
  deliberately unbound because they do not work on Wayland; do not restore
  them without asking.
- Mode-specific binds use `bind --mode=ex` (completion via
  `ex.next_completion` / `ex.prev_completion`) and `bind --mode=input`
  (`focusinput -n` / `-N`). `fillcmdline` pre-fills the command line instead
  of running a command immediately.
- Reload in place with:

  ```
  composite sanitise tridactylconfig; source_quiet ~/.config/tridactyl/tridactylrc
  ```

  Fix the source file, then ask the user to run the command in Tridactyl; the
  agent has no browser window to run it.

## Tridactyl helpers and newtab

- Helper scripts listed under Paths load relative to `tridactylrc` via `js -r`;
  keep them in `~/.config/tridactyl/`.
- Completion cycling bindings preview the focused completion with
  `composite ex.next_completion ; ex.execute_ex_on_completion fillcmdline_nofocus`.
- `open-completion.js` handles `qute-ctrl-return`: `tabopen` and its aliases are
  forced to `-b` so the tab opens in the background and the command line stays
  in the current tab for opening several candidates; `open` stays in the
  current tab and navigation destroys the command-line iframe. Preserve this
  distinction when changing completion execution.
- Normal-mode `Escape` calls `qute-escape`, which delegates to `tri.quteEscape`
  in `commandline-layout.js` to cancel an early Escape race before the ex input
  has focus. That helper also owns the 50% viewport cap and the
  `data-qute-pending` reveal state; see the `firefox` skill for the CSS hooks.
- `gopass.js` is a thin adapter for `~/.local/bin/gopass-menu`: it sends only
  the current hostname on stdin with a fixed `--mode` and
  `--username-source`, and requires the active Hyprland window class to be
  `firefox`. `gopass.js` restores the last focused editable text field,
  enters input mode, and aborts with a status message if no editable text
  field is focused; Tridactyl's normal-mode Escape unfocuses the field, and
  input mode keeps `wtype` keys from hitting normal-mode bindings. If the
  native helper returns non-zero or throws, `gopass.js` blurs the field and
  returns to normal mode.
  `gopass-menu --url-stdin` filters entries by hostname segments;
  `--mode login|username|password|otp` types directly via `wtype`. Set
  `GOPASS_MENU_AUTO_SINGLE=1` to skip `fuzzel` when the URL filter leaves
  exactly one match. Keep credentials out of Tridactyl, and keep the backend
  browser-agnostic for future qutebrowser or Nyxt adapters.
- Newtab override: `set newtab about:newtab` plus `DocStart`/`DocLoad` autocmds
  that run `newtab.js`. It reads local `newtab.html`/`newtab.css` through the
  native messenger, stores settings in `localStorage` (default 9 items), and
  guards async data loads with a request id.

## Search engines and quickmarks

Search engine data is shared with qutebrowser; see the `qutebrowser` skill
for the YAML schema and template placeholders. `searchengines.tmpl` clears
the map with `js tri.config.set("searchurls", {})`, emits
`set searchurls.<name> ...` per engine, sets `searchengine` to the configured
default and emits `quickmark` lines. Add engines or quickmarks to the YAML,
never to the generated file. The `org_link` field is used only by the Emacs
template.

## Verification

There is no static validator for tridactylrc. Check the diff, ask the user to
apply and reload Tridactyl, then have them check `:messages` or the Firefox
console for errors. Run `node --check` and `prettier --check` on changed
Tridactyl helper JS; keep the mode line at the end of the file (`vim:
filetype=vim`) and the section comments so the file stays readable in Emacs
and Vim. For headless Firefox/Marionette recipes covering temporary profiles,
synthetic keys, command-line/newtab checks and test fixture data, see the
[firefox testing reference](../firefox/references/testing.md).

## References

- Project: `docs/software.org`, `docs/externals.org`.
- Upstream: https://github.com/tridactyl/tridactyl
