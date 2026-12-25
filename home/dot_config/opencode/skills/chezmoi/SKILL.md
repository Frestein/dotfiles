---
name: chezmoi
description: >-
  Use when working with chezmoi-managed dotfiles in this repository —
  editing ~/.config files, adding or renaming dotfiles, changing templates,
  externals or scripts, or whenever the user mentions chezmoi or dotfiles.
  Never run chezmoi apply, status, diff, init, update, add --encrypt,
  re-add or execute-template.
---

# Chezmoi source-state workflow

## Iron rules

1. The chezmoi source tree is the single source of truth. Edit source files;
   never edit deployed targets. Removing an obsolete deployed target that has
   no source counterpart is allowed only after explicit user approval obtained
   through the `question`/`ask` tool when available; remove only that approved
   target.
2. Never run `chezmoi apply`, `chezmoi status`, `chezmoi diff`, `chezmoi init`,
   `chezmoi update`, `chezmoi add --encrypt`, `chezmoi re-add` (including
   `--re-encrypt`) or `chezmoi execute-template`. They can render, decrypt or
   re-encrypt secrets through GPG, copy deployed files back into the source
   state, re-render the config, or apply the source state.
   `execute-template` can render secret-backed templates. A non-interactive
   agent cannot answer pinentry, and secret values could leak into the
   conversation; the user performs these operations personally.
3. Never read target files containing secrets or local state:
   - decrypted results of `encrypted_*` sources
     (`~/.config/qutebrowser/quickmarks`, `~/.config/qutebrowser/web_exclude.txt`,
     `~/.config/YouTube Music/config.json`, `~/.config/dnscrypt-proxy/private.toml`,
     `~/.config/dnscrypt-proxy/allowed-names.txt`,
     `~/.config/dnscrypt-proxy/domains-blocklist-local-additions.txt`,
     `~/.config/sing-box/rules.txt`, `~/zapret/hostlists/*.txt`,
     `~/.config/emacs/user-lisp/biome-coords.el`);
   - rendered results of templates calling `gopass` or other secret backends
     (`~/.config/authinfo`, `~/.config/nvchecker/keyfile.toml`,
     `~/.config/msmtp/config`);
   - credential material and runtime state (`~/.ssh/*`, `~/.gnupg/*`,
     browser profiles, token stores);
   - target paths that `home/.chezmoiignore` excludes because they are local,
     generated, or secret-bearing.
     Entries such as `**/node_modules/` or `**/__pycache__/` are build noise, not a secrecy signal.
4. Reading is allowed: any file in the source tree (including `private_*` and
   ordinary templates — `private_` only sets target permissions, it does not
   mean secret), the agent's own skills under `~/.config/opencode/skills/`,
   and plain target files that are exact copies of source. Prefer the source
   copy anyway.
5. Never edit `encrypted_*.asc` sources. Ask the user to run
   `chezmoi edit --apply <target>` when a secret must change.

## Path map

Only non-obvious mappings are listed. Most configs follow
`home/dot_config/<name>` → `~/.config/<name>`; `dot_` and the directory
structure cover the rest.

| Target                                                                | Source                                                                                           |
| --------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `~/.config/doom/config.el`                                            | `home/dot_config/doom/config.org` (tangled)                                                      |
| `~/.config/doom/config/fr-*.el`                                       | `home/dot_config/doom/config.org` (tangled)                                                      |
| `~/.config/doom/init.el`                                              | `home/dot_config/doom/config.org` (tangled)                                                      |
| `~/.config/doom/packages.el`                                          | `home/dot_config/doom/config.org` (tangled)                                                      |
| `~/.config/doom/config/fr-overrides.el`                               | `home/dot_config/doom/overrides.org` (tangled)                                                   |
| `~/.config/doom/README.org`                                           | `home/dot_config/doom/config.org` (symlink)                                                      |
| `~/.config/doom/bookmarks.eld`                                        | `home/dot_config/doom/encrypted_bookmarks.eld.asc` (encrypted; never read the target)            |
| `~/.config/emacs/user-lisp/*.el`                                      | `home/dot_config/emacs/user-lisp/*.el.tmpl` (generated)                                          |
| `~/.config/emacs/user-lisp/native-module.el`                          | `home/dot_config/emacs/user-lisp/native-module.el`                                               |
| `~/.config/emacs/user-lisp/biome-coords.el`                           | `home/dot_config/emacs/user-lisp/encrypted_private_biome-coords.el.asc` (encrypted)              |
| `~/.config/fish/`                                                     | `home/dot_config/private_fish/`                                                                  |
| `~/.config/fish/conf.d/25-fzf-conf.fish`                              | `home/dot_config/private_fish/conf.d/25-fzf-conf.fish.tmpl` (generated)                          |
| `~/.config/qutebrowser/`                                              | `home/dot_config/private_qutebrowser/`                                                           |
| `~/.config/qutebrowser/searchengines.py`                              | `home/dot_config/private_qutebrowser/searchengines.py.tmpl` (generated)                          |
| `~/.config/qutebrowser/greasemonkey/advanced-content-blocker.user.js` | `home/dot_config/private_qutebrowser/greasemonkey/private_advanced-content-blocker.user.js.tmpl` |
| `~/.config/tridactyl/searchengines`                                   | `home/dot_config/tridactyl/searchengines.tmpl` (generated)                                       |
| `~/.config/mpv/shaders`                                               | `home/dot_config/mpv/symlink_shaders` (symlink)                                                  |
| `~/.local/libexec/askpass`                                            | `home/dot_local/libexec/executable_askpass`                                                      |
| `~/.config/authinfo`                                                  | `home/dot_config/private_authinfo.tmpl` (target is sensitive)                                    |

In source names, `dot_` becomes `.`, `private_` sets restrictive permissions, `executable_` sets the executable bit, and `.tmpl` is removed after rendering.

## Path conventions

- Skills refer to deployed configuration by its target path (`~/.config/...`).
- Files that exist only in the source state are referenced from the
  repository root (`home/...`), including `home/.chezmoi...` for chezmoi
  metadata.
- Keep source/target mappings in this skill; other skills should point here
  instead of repeating them.

## Safe verification

- Read source files directly.
- Use `git status` and `git diff` in the repository root.
- `chezmoi source-path <target>` and `chezmoi managed` are safe: they read metadata, not secret values.
- Show the resulting `git diff` to the user and ask them to run `chezmoi apply`.
- Terminal-launched diffs: the session exports `LESS='-i -M -F'` and
  `[diff] pager = "delta"`; short diffs make `less` exit immediately and close
  a single-command terminal such as `footclient`. Guard interactive
  `chezmoi diff` invocations with
  `env 'DELTA_PAGER=less -R -+F' chezmoi diff` (the same pattern is used by
  `singboxctl`/`dnscryptctl` menu diffs; see the hyprland skill's
  `references/waybar.md` for Waybar clicks).

## Debug logs

`chezmoi --debug` prints the stdout of external commands (`gopass`, `gpg`, ...)
and rendered file contents in `output=`, `contents=`, `data=` and `plaintext=`.
These fields contain secrets — never copy raw debug output into chat or an issue.

The agent must not run `chezmoi status`, `diff`, `apply`, `init` or `update`,
even with `--debug`. Ask the user to capture timings with redaction instead:

```sh
chezmoi --debug status 2>&1 \
  | sed -E 's/(output|data|value|contents|plaintext)=".*"/\1="<redacted>"/g' \
  > /tmp/opencode/chezmoi-debug.log
```

The redaction keeps `time=`, `msg=`, `name=` and `duration=` — enough to find
slow steps. Read `/tmp/opencode/chezmoi-debug.log`, then delete it.

## Special files

- `home/.chezmoiignore` — target paths deliberately left unmanaged; also a hint about local state that should not be read.
- `home/.chezmoiexternals/*.toml.tmpl` — external dependencies. `chezmoi
apply` installs them from the local cache; `refreshPeriod` controls
  periodic re-downloads. After changing an upstream URL or a pin, the user
  runs `chezmoi apply -R` to force a refresh.
  Keep archive recipes focused on the upstream source: do not use `include` or
  `exclude` to trim files that an upstream layout change could move or rename.
  Hide auxiliary files such as documentation, tests, assets and license
  variants with `home/.chezmoiignore` instead. They stay installed, which preserves
  license notices, but stop adding noise to `chezmoi status`.
- `home/.chezmoiscripts/` — `run_once_*` and `run_onchange_*` hooks.
- `home/.chezmoi.toml.tmpl` — GPG encryption plus `delta` pager and `nvim` merge command: another reason never to run chezmoi commands without a TTY.

## Workflow

1. Locate the source file using the path map or `chezmoi source-path`.
2. Read it. In a `.tmpl`, preserve every `{{ ... }}` token; escape nested braces as `{{ "{{" }}`.
3. Edit the source only. Keep `dot_`, `private_`, `executable_` prefixes and the `.tmpl` suffix intact.
4. Show `git diff`, then ask the user to run `chezmoi apply`.
5. Deleting a source file does not remove its deployed target on `chezmoi
apply`. Obtain explicit approval through `question`/`ask` (or plain text when
   unavailable), then remove only that obsolete target; otherwise ask the user
   to delete it manually.
6. Before renaming files or changing attributes/templates, read
   `references/chezmoi-conventions.md`.
