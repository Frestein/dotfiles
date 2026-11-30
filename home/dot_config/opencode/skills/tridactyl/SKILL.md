---
name: tridactyl
description: >-
  Use when editing this repository's Tridactyl configuration — tridactylrc,
  searchengines.tmpl, themes — adding binds, quickmarks or search engines for
  Tridactyl in Firefox, or when the user mentions tridactylrc or Tridactyl.
  Qutebrowser has its own skill.
---

# Tridactyl

The config lives in `home/dot_config/tridactyl/` and deploys to
`~/.config/tridactyl/`. Follow the `chezmoi` skill for source-state rules;
the user applies changes. Tridactyl is the Firefox counterpart of
qutebrowser and shares its search engine data with it.

## Path map

| Target                                        | Source                                                        |
| --------------------------------------------- | ------------------------------------------------------------- |
| `~/.config/tridactyl/tridactylrc`             | `home/dot_config/tridactyl/tridactylrc` (watched)             |
| `~/.config/tridactyl/searchengines`           | `home/dot_config/tridactyl/searchengines.tmpl` (generated)    |
| `~/.config/tridactyl/themes/gruvbox-dark.css` | `home/dot_config/tridactyl/themes/gruvbox-dark.css`           |
| `.dir-locals.el`                              | `home/dot_config/tridactyl/.dir-locals.el` (Emacs imenu only) |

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
- Unbind a default before rebinding the same key chain, as the existing config
  does for `t`, `T`, `b`, `B` and others. The `;x`, `;X`, `;c` and `;:` binds
  are deliberately unbound because they do not work on Wayland; do not
  restore them without asking.
- Mode-specific binds use `bind --mode=ex` (completion via
  `ex.next_completion` / `ex.prev_completion`) and `bind --mode=input`
  (`focusinput -n` / `-N`). `fillcmdline` pre-fills the command line instead
  of running a command immediately.
- `\rc` reloads in place:

  ```
  composite sanitise tridactylconfig; source ~/.config/tridactyl/tridactylrc
  ```

  Fix the source file, then ask the user to press that chain; the agent has no
  browser window to press keys in.

## Search engines and quickmarks

`home/.chezmoidata/searchengines.yaml` is shared with qutebrowser. It defines
`instances`, `default`, `start_page`, `engines` (`group`, `name`, `url`) and
`quickmarks` (`key`, `url`). `home/.chezmoitemplates/search-url.tmpl` resolves
`{instance:<name>}` to a host and `{query}` to the browser placeholder — `%s`
for Tridactyl, `{}` for qutebrowser.

`searchengines.tmpl` clears the map with
`js tri.config.set("searchurls", {})`, emits `set searchurls.<name> ...` per
engine, sets `searchengine` to the configured default and emits `quickmark`
lines. Add engines or quickmarks to the YAML, never to the generated file.
The `org_link` field is used only by the Emacs template.

## Verification

There is no static validator for tridactylrc. Check the diff, ask the user to
apply and reload with `\rc`, then have them check `:messages` or the Firefox
console for errors. Keep the mode line at the end of the file (`vim:
filetype=vim`) and the section comments so the file stays readable in Emacs
and Vim.

## References

- Project: `docs/software.org`, `docs/externals.org`.
- Upstream: https://github.com/tridactyl/tridactyl
