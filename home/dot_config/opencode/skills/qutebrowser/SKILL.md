---
name: qutebrowser
description: >-
  Use when editing this repository's qutebrowser configuration — config.py,
  gruvbox.py, greasemonkey and userscripts, search engines, advanced content
  blocker rules — or when the user mentions qutebrowser, qb, ACB or qute
  keybindings. Tridactyl in Firefox has its own skill.
---

# Qutebrowser

The config lives in `home/dot_config/private_qutebrowser/` and deploys to
`~/.config/qutebrowser/`. Follow the `chezmoi` skill for source-state rules;
the user applies changes. `docs/software.org` documents the layout and the
content blocker data flow.

## Path map

| Target                                                                | Source                                                                                           |
| --------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `~/.config/qutebrowser/config.py`                                     | `home/dot_config/private_qutebrowser/config.py`                                                  |
| `~/.config/qutebrowser/gruvbox.py`                                    | `home/dot_config/private_qutebrowser/gruvbox.py`                                                 |
| `~/.config/qutebrowser/searchengines.py`                              | `home/dot_config/private_qutebrowser/searchengines.py.tmpl` (generated)                          |
| `~/.config/qutebrowser/greasemonkey/<name>.user.js`                   | `home/dot_config/private_qutebrowser/greasemonkey/` or externals                                 |
| `~/.config/qutebrowser/userscripts/<name>`                            | `home/dot_config/private_qutebrowser/userscripts/executable_<name>`                              |
| `~/.config/qutebrowser/greasemonkey/advanced-content-blocker.user.js` | `home/dot_config/private_qutebrowser/greasemonkey/private_advanced-content-blocker.user.js.tmpl` |

Never read or edit these deployed targets: `quickmarks`, `web_exclude.txt` and
`acb-rules.json` come from `encrypted_*` sources or are local state. Never edit
the `encrypted_*.asc` sources either; ask the user to run
`chezmoi edit --apply <target>` when such data must change.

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
- Reload from the browser: `\rc` = `:config-source`, `\rg` =
  `:greasemonkey-reload`, `\ra` = `:adblock-update`. The `\b*` chain drives the
  content blocker picker.

## Search engines and quickmarks

`home/.chezmoidata/searchengines.yaml` is the single source. It defines
`instances`, `default`, `start_page`, `engines` (`group`, `name`, `url`) and
`quickmarks` (`key`, `url`). `home/.chezmoitemplates/search-url.tmpl` replaces
`{instance:<name>}` with the configured host and `{query}` with the
browser-specific placeholder: `{}` for qutebrowser, `%s` for Tridactyl.

The qutebrowser template fills `c.url.searchengines` and generates `go<key>` /
`gn<key>` bindings for quickmarks. Add an engine or quickmark to the YAML, not
to the generated `searchengines.py`. The `org_link` field is only used by the
Emacs template and is irrelevant here.

## Userscripts and the content blocker

- Greasemonkey scripts under `greasemonkey/` are injected into pages and need
  `@match` metadata. Scripts under `userscripts/` are spawned by commands and
  need the `executable_` prefix in the source name. External scripts are
  declared in `docs/externals.org`; refresh them with `chezmoi apply -R`, not
  by editing deployed files.
- The advanced content blocker template reads `encrypted_private_acb-rules.json.asc`
  with `include | decrypt | fromJson` and generates one `@match` per domain.
  Never paste decrypted rules into chat or into a public template. Rules are
  edited via the picker (`\bp` start, `\bq` stop, `\ba` save); the save helper
  uses `wl-paste`, so it is Wayland-only. See `docs/software.org` for the full
  flow.
- `chezmoi-watcher.service` watches `config.py` and `acb-rules.json` and
  re-adds them to the source state; the agent must not re-add them itself.

## Verification

1. Syntax check without writing bytecode:
   `python3 -c "import ast, pathlib; ast.parse(pathlib.Path('home/dot_config/private_qutebrowser/config.py').read_text())"`
   — the qutebrowser imports are type stubs, so importing the file is not a
   valid check.
2. `ruff check` / `ruff format --check` if available; the file uses `# noqa`
   and `# fmt: off` markers, so preserve them.
3. Show `git diff`, then ask the user to apply and reload with `:config-source`
   and `:greasemonkey-reload`. Config errors appear in `qute://log`.

## References

- Project: `docs/software.org`, `docs/externals.org`.
- Upstream: https://qutebrowser.org/doc/help/configuring.html
