---
name: emacs
description: >-
  Use when editing this repository's Emacs/Doom configuration — config.org,
  init.el, packages.el, local modules, snippets or user-lisp templates — or
  when the user mentions Doom Emacs, org-babel tangle, generated config.el,
  encrypted bookmarks or password-store in Emacs.
---

# Emacs / Doom

The config lives in `home/dot_config/doom/` and `home/dot_config/emacs/` and
deploys to `~/.config/doom/` and `~/.config/emacs/`. Follow the `chezmoi` skill
for source-state rules; the user applies changes. Use the `emacsclient` skill
for all Emacs evaluation — never `emacs --batch`.

## Path map

| Target                                   | Source                                                           |
| ---------------------------------------- | ---------------------------------------------------------------- |
| `~/.config/doom/config.el`               | `home/dot_config/doom/config.org` (tangled, generated)           |
| `~/.config/doom/README.org`              | symlink to `config.org`                                          |
| `~/.config/doom/init.el`                 | `home/dot_config/doom/init.el`                                   |
| `~/.config/doom/packages.el`             | `home/dot_config/doom/packages.el`                               |
| `~/.config/doom/modules/**`              | `home/dot_config/doom/modules/**`                                |
| `~/.config/doom/snippets/**`             | `home/dot_config/doom/snippets/**`                               |
| `~/.config/doom/encrypted_bookmarks.eld` | `encrypted_bookmarks.eld.asc` (encrypted; never read the target) |
| `~/.config/emacs/user-lisp/*.el`         | `home/dot_config/emacs/user-lisp/*.el.tmpl` (generated)          |

## Source versus generated

- `config.org` is the literate source; `config.el` is tangled from it and is
  marked `linguist-generated` in `.gitattributes`. Edit the Org file, tangle,
  and commit source plus regenerated output. `README.org` is a symlink to
  `config.org`, not a separate document.
- `user-lisp/*.el.tmpl` renders search URLs from
  `.chezmoidata/searchengines.yaml` and identity data from chezmoi config;
  edit the templates or their data, not the deployed `.el` files.
- `encrypted_bookmarks.eld.asc` is a protected source with `skip-worktree` and
  is watched by `chezmoi-watcher.service`. Never read the decrypted target or
  edit the ciphertext; ask the user to run `chezmoi edit --apply`.

## Conventions

- Keep Org section headers and `#+begin_src` blocks. Blocks marked
  `:tangle no :eval no` stay out of `config.el`; ordinary elisp blocks tangle
  to it by default.
- `init.el` is the Doom module declaration (`doom!`); enable modules there and
  pin extra packages in `packages.el` with `package!` / `unpin!`.
- Local modules live under `modules/<category>/<name>/` with an
  `empty_dot_doommodule` marker plus `config.el`, `packages.el` and `autoload/`.
  Keep that layout when adding one.
- Write `map!` calls flat and separately: prefix keywords (`:leader`,
  `:localleader`, `:prefix`) go before `:desc` and state keys (`:n`, `:i`, …),
  and a state applies only to the next key pair. Split unrelated binding
  groups into separate `map!` calls instead of nesting them.
- `config.org` sets up gopass/password-store. Never invoke gopass or read
  secret backends, and do not document user-specific command keybindings in
  this skill (see `AGENTS.md`).
- Narrow tasks belong to the existing Emacs skills (`emacsclient`, `dired`,
  `open`, `highlight`, …); point to them instead of duplicating instructions.

## Verification

1. Tangle with `emacsclient`, then inspect the generated file:
   `emacsclient --eval '(progn (find-file "/abs/path/to/config.org") (org-babel-tangle))'`.
2. Check parentheses and byte-compile changed elisp with `emacsclient` as
   described in the `emacsclient` skill.
3. Show `git diff` and ask the user to apply, run `doom sync` when
   `init.el`/`packages.el` changed, and restart Emacs for the rest.

## References

- `AGENTS.md`, `docs/externals.org`, `docs/chezmoi-watcher.org`.
- https://doomemacs.org/documentation/install/
