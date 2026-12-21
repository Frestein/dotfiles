---
name: qutebrowser
description: >-
  Use when editing this repository's qutebrowser configuration — config.py,
  gruvbox.py, greasemonkey and userscripts, search engines, advanced content
  blocker rules — or when the user mentions qutebrowser, qb, ACB or qute
  keybindings. Tridactyl in Firefox has its own skill.
---

# Qutebrowser

The config lives in `~/.config/qutebrowser/`. Follow the `chezmoi` skill for
source-state rules; the user applies changes. `docs/software.org` documents
the layout and the content blocker data flow.

## Paths

- `~/.config/qutebrowser/config.py`
- `~/.config/qutebrowser/gruvbox.py`
- `~/.config/qutebrowser/user.css`
- `~/.config/qutebrowser/searchengines.py` (generated)
- `~/.config/qutebrowser/greasemonkey/<name>.user.js` (or externals)
- `~/.config/qutebrowser/userscripts/<name>`
- `~/.config/qutebrowser/qute-translate-popup/gruvbox-dark.json` (external
  palette)
- `~/.config/qutebrowser/greasemonkey/advanced-content-blocker.user.js`
  (generated from a template)

Never read or edit these deployed targets: `quickmarks`, `web_exclude.txt` and
`acb-rules.json` come from `encrypted_*` sources or are local state. Never edit
the `encrypted_*.asc` sources either; ask the user to run
`chezmoi edit --apply <target>` when such data must change.

## Sensitive logs

`qute-gopass` sends only the current hostname to `~/.local/bin/gopass-menu`;
credentials stay out of qutebrowser and are typed by `wtype`. Do not open or
request `qute://log`, and never ask the user to paste it. Treat logs and crash
reports as sensitive until credentials have been redacted. `qute://log` is an
in-memory page, not a file, so path-based read policies cannot protect it.

Do not edit generated files. Change their sources instead: the
`searchengines.py.tmpl` template, the ACB template, the data in
`home/.chezmoidata/searchengines.yaml`, or the external declarations in
`docs/externals.org` (tangled to `home/.chezmoiexternals/qutebrowser.toml.tmpl`).

## config.py conventions

- At the top, `c` (`ConfigContainer`) and `config` (`ConfigAPI`) are annotated
  with imports used only for type checking. They shadow globals injected by
  qutebrowser; the `# noqa` / `pylint: disable` comments are deliberate.
- `c.<option> = <value>` sets a global option. Use
  `config.set(<option>, <value>, <url_pattern>)` for per-site overrides,
  grouped inside `# fmt: off` / `# fmt: on` blocks.
- `config.load_autoconfig()` opts into the local `autoconfig.yml` (ignored by
  chezmoi) so `:set` / `:bind` changes survive restarts. It is called before
  the rest of the file, so config.py wins. If a setting "doesn't stick", check
  autoconfig.yml with the user, never edit it directly.
- `config.source("gruvbox.py")` and `config.source("searchengines.py")` load
  sibling files with `c` and `config` still available. Adding a new sourced
  file requires editing config.py.
- Keybindings use the `bind` / `unbind` aliases of `config.bind` /
  `config.unbind`. Unbind defaults before reusing a key chain; `mode=` limits a
  binding to `command`, `insert`, `caret`, etc. `spawn -u <script>` runs a
  userscript, `jseval --quiet --world main` runs page-context JS.
- The Russian-to-English keyboard mapping is built from `ru_keys` / `en_keys`;
  `config.unbind(".")` precedes it. Keep both halves in sync.
- Reload from the browser with `:config-source`, `:greasemonkey-reload`
  and `:adblock-update`. The content blocker picker has its own binding
  chain in the config. Options removed from the config persist across
  restarts; use `:config-source --clear` to reset them. Prompt geometry and
  tree changes apply to newly opened prompts.
- Theme colors live in `gruvbox.py`; Qt-side QSS and monkeypatches for menus,
  tooltips, prompts and the completion delegate live in `config.py` under
  `UI patches` and depend on qutebrowser 3.7.0 internals. Keep them idempotent
  across `:config-source`. The page scrollbar styles in `user.css` must keep
  their thumb alphas in sync with `_scrollbar_qss()` in `config.py`. Firefox's
  chrome/about theme, Tridactyl theme and newtab carry synced copies of this
  palette; see the `firefox` skill before changing it.

## Search engines and quickmarks

`home/.chezmoidata/searchengines.yaml` is the single source. It defines
`instances`, `default`, `start_page`, `engines` (`group`, `name`, `url`) and
`quickmarks` (`key`, `url`). `home/.chezmoitemplates/search-url.tmpl` replaces
`{instance:<name>}` with the configured host and `{query}` with the
browser-specific placeholder: `{}` for qutebrowser, `%s` for Tridactyl.

The qutebrowser template fills `c.url.searchengines` and generates `go<key>` /
`gn<key>` bindings for quickmarks. Add an engine or quickmark to the YAML, not
to the generated `searchengines.py`. The `org_link` field is only used by the
Emacs template and is irrelevant here. The `translate` alias reads its Mozhi
instance from the generated `c.url.searchengines["trans-mozhi"]` entry, so
`searchengines.instances.mozhi` remains the source of truth.

## Userscripts and the content blocker

- Greasemonkey scripts under `greasemonkey/` are injected into pages and need
  `@match` metadata. Scripts under `userscripts/` are spawned by commands and
  need the `executable_` prefix in the source name. External scripts are
  declared in `docs/externals.org`; ask the user to refresh them with
  `chezmoi apply -R`, not by editing deployed files.
- The advanced content blocker template reads `encrypted_private_acb-rules.json.asc`
  with `include | decrypt | fromJson` and generates one `@match` per domain.
  Never paste decrypted rules into chat or into a public template. Rules are
  edited through the picker commands; the save helper uses `wl-paste`, so it
  is Wayland-only. See `docs/software.org` for the full flow.
- `qute-gopass` is a thin adapter for `~/.local/bin/gopass-menu`: it sends the
  `QUTE_URL` hostname on stdin, enters insert mode through `QUTE_FIFO`, and
  leaves it again when the helper returns non-zero. A cancelled selection
  exits cleanly with status 0 after restoring normal mode. If entering insert
  mode fails, it aborts instead of launching the helper. The `gopass-pass`
  command in `config.py` checks `tab.elements.find_focused` and accepts
  `elem.is_editable(strict=True)` or inherited contenteditable fields before
  spawning the userscript; `:config-source` re-registers the command. It requires
  the active Hyprland class `org.qutebrowser.qutebrowser`. The shared backend
  and Tridactyl adapter are described in the Tridactyl skill. Keep
  credentials out of qutebrowser.
- `chezmoi-watcher.service` watches `quickmarks` and `acb-rules.json` and
  re-adds them to the source state; the agent must not re-add them itself.
  `config.py` is source-first: edit its worktree source, not the deployed target.

## Verification

1. Syntax check without writing bytecode:

   ```sh
   python3 -c "import ast, pathlib; ast.parse(pathlib.Path('$(chezmoi source-path ~/.config/qutebrowser/config.py)').read_text())"
   ```

   The qutebrowser imports are type stubs, so importing the file is not a
   valid check.

2. `ruff check` / `ruff format --check` if available; the file uses `# noqa`
   and `# fmt: off` markers, so preserve them.
3. Show `git diff`, then ask the user to apply and reload with `:config-source`
   and `:greasemonkey-reload`. Config errors appear in `qute://log`; ask the
   user to inspect it locally and redact credentials before sharing an excerpt.

## References

- Project: `docs/software.org`, `docs/externals.org`.
- Upstream: https://qutebrowser.org/doc/help/configuring.html
