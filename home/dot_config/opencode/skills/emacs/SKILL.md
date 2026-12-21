---
name: emacs
description: >-
  Use when editing this repository's Emacs/Doom configuration — config.org,
  init.el, packages.el, local modules, snippets or user-lisp templates — or
  when the user mentions Doom Emacs, org-babel tangle, generated config.el,
  encrypted bookmarks or password-store in Emacs.
---

# Emacs / Doom

The config lives in `~/.config/doom/` and `~/.config/emacs/`. Follow the
`chezmoi` skill for source-state rules and ask the user to apply changes. Use
the `emacsclient` skill for live Emacs evaluation. Isolated repository checks
may use `emacs-batch-eval`; this exception overrides the `emacsclient` skill's
blanket `emacs --batch` prohibition because it never touches the live daemon.

## Path map

- `~/.config/doom/config.el` (tangled from source `config.org`)
- `~/.config/doom/config/fr-*.el` (tangled from source `config.org`)
- `~/.config/doom/init.el` (tangled from source `config.org`)
- `~/.config/doom/packages.el` (tangled from source `config.org`)
- `~/.config/doom/config/fr-overrides.el` (tangled from source `overrides.org`)
- `~/.config/doom/README.org` (symlink to source `config.org`)
- `~/.config/doom/modules/**`
- `~/.config/doom/snippets/**`
- `~/.config/doom/bookmarks.eld` (encrypted source; never read the target)
- `~/.config/emacs/user-lisp/*.el` (templates, generated)
- `~/.config/emacs/user-lisp/native-module.el` (plain source)
- `~/.config/emacs/user-lisp/biome-coords.el` (encrypted source; never read the target)

Doom is split across repositories: core (`doomemacs/core`), official modules
(`doomemacs/modules`) and community modules (`doomemacs/modules-contrib`).
Modules load in `doom-module-load-path` order: `$DOOMDIR/modules`, then
`~/.config/emacs/modules`, then
`~/.config/emacs/sources/doom+/modules`. The first match wins, so a local
module shadows an official one with the same name.

## Source versus generated

- `config.org` is the literate source; `config.el` is tangled from it and is
  marked `linguist-generated` in `.gitattributes`. `config.org` also tangles
  its sections into `config/fr-*.el` fragments, which `config.el` loads in
  explicit order with `load!`, the `(doom! ...)` module selection into
  `init.el`, and package declarations into `packages.el`.
  `overrides.org` holds adapted Doom advice overrides and tangles to
  `config/fr-overrides.el`, also marked generated. Edit the Org files, tangle,
  and commit sources plus regenerated outputs. `README.org` is a symlink to
  `config.org`, not a separate document.
- `user-lisp/*.el.tmpl` renders search URLs from
  `home/.chezmoidata/searchengines.yaml` and identity data from chezmoi config;
  edit the templates or their data, not the deployed `.el` files.
  `user-lisp/` is added to `load-path` before Doom's module config files, so
  `user-lisp/native-module.el` holds shared helpers for locally built native
  modules and `config.org` plus module `config.el` files load it with `require`
  instead of defining `fr/native-module-*` in `config.org`.
  `user-lisp/biome-coords.el` is decrypted from
  `user-lisp/encrypted_private_biome-coords.el.asc` and loaded with `require`.
- `encrypted_bookmarks.eld.asc` is a protected source with `skip-worktree` and
  is watched by `chezmoi-watcher.service`. Never read the decrypted target or
  edit the ciphertext; ask the user to run `chezmoi edit --apply`.

## Conventions

- Keep Org section headers and `#+begin_src` blocks. Blocks marked
  `:tangle no :eval no` stay out of tangled outputs; blocks without an
  explicit `:tangle` go to `config.el`, while section blocks declare their
  `config/fr-*.el` fragment. Tangle by overriding the default `:tangle no`
  (see Verification).
- Edit the `(doom! ...)` block in `config.org` to enable Doom modules; it
  tangles to `init.el`. Manage packages with `package!`/`unpin!` blocks in
  `config.org` that tangle to `packages.el`.
- Elisp file headers use the path relative to the config root, without
  `$DOOMDIR`: `;;; <path> -*- lexical-binding: t; -*-`. Package manifests use
  `;;; <path> -*- no-byte-compile: t; -*-` instead of a separate
  `no-byte-compile` line.
- In `autoload/` files, put a file-level conditional cookie
  (`;;;###if` / `;;;###unless`) on the line directly after the file header,
  with no blank line before it, and keep a blank line after it. An
  `;;;###autoload` cookie follows the opposite rule: separate it from
  preceding code with a blank line and attach it directly to the form it
  annotates.
- In `lexical-binding: t` files, load a package before `let`-binding its
  variables. If the `let` runs first, the variable gets a lexical binding
  and the package's later `defvar` can fail, especially after AOT
  compilation, with `Defining as dynamic an already lexical var: ...`:

  ```elisp
  (require 'some-package)
  (let ((some-package-option ...))
    ...)
  ```

- Local modules live under `modules/<category>/<name>/` with `config.el`,
  `packages.el` and `autoload/`. `.doommodule` is optional; empty markers are
  unnecessary and can confuse docs navigation, so omit them until the file
  carries real v3 metadata.
- Write `map!` calls flat and separately: prefix keywords (`:leader`,
  `:localleader`, `:prefix`) go before `:desc` and state keys (`:n`, `:i`, …),
  and a state applies only to the next key pair. Split unrelated binding
  groups into separate `map!` calls instead of nesting them.
- Use `setopt` instead of `setq` for `defcustom` options: it honors custom
  setters and keeps `customize` state consistent. Reserve `setq` for plain
  variables.
- Use `setq-hook!` instead of `add-hook` with a lambda that only sets
  variables: it sets them buffer-locally, is idempotent, and `unsetq-hook!`
  removes it.
- Use the `add-hook!` shorthand only with a bare mode or feature name that
  does not already end in `-hook` or `-functions`: `(add-hook! doom-first-input ...)`
  expands to `doom-first-input-hook`, while unquoted `eshell-mode-hook` becomes
  the nonexistent `eshell-mode-hook-hook`. For a full hook variable, quote it:
  `(add-hook! 'eshell-mode-hook :append ...)`.
- Name keybinding helpers `fr/<module>--init-map-h`, where `<module>` is the
  module directory name (`fr/youtube--init-map-h` in `app/youtube`), and keep
  their docstrings in one form: `"Initialize <name> keybindings."` — `<name>`
  is the mode or module name, without a possessive, one line ending with a
  period.
- `config.org` sets up gopass/password-store. Never invoke gopass or read
  secret backends, and do not document user-specific command keybindings in
  this skill (see `AGENTS.md`).
- Narrow tasks belong to the existing Emacs skills (`emacsclient`, `dired`,
  `open`, `highlight`, …); point to them instead of duplicating instructions.

## Hooks

- `run-hooks` calls each hook function with no arguments. A minor-mode command
  called from a hook therefore receives `nil`, which in `define-minor-mode`
  enables the mode from Lisp; it does not toggle it. Toggling is interactive
  or requires an explicit `'toggle` argument. Enable global minor modes once
  with `:config (some-mode 1)`, not from a major-mode hook.
- `define-derived-mode` runs the parent mode hook as well as the child mode
  hook when the child mode is entered.

## Clipboard

- On PGTK/Wayland, `gui-get-selection` and `x-get-clipboard` can return nil
  while another application owns the clipboard, even when text is available.
  Prefer `wl-paste` for text, but never call it while Emacs owns the
  clipboard: `wl-paste` then waits for Emacs to serve the selection while
  Emacs waits for `wl-paste`, which deadlocks. Check
  `gui-backend-selection-owner-p` first and return nil so the caller uses the
  kill-ring.
- Returning clipboard text from `interprogram-paste-function` drops text
  properties such as the Evil yank type. Return nil when Emacs owns the
  clipboard or when the text matches `car kill-ring`.
- Use `wl-paste --list-types` and `wl-paste --type MIME` to select a format,
  and `wl-copy --type MIME` to set it. `--no-newline` avoids appending a
  newline to pasted text.
- Treat clipboard data as bytes. For binary formats, use unibyte buffers and
  `no-conversion` for `coding-system-for-read`/`coding-system-for-write`;
  text insertion or UTF-8 conversion corrupts images and other binary data.

## Docstrings

- Start with an imperative one-line summary: a complete sentence ending with
  a period that mentions every argument.
- Write argument names in upper case (`DAEMON`, `USER-P`) and describe the
  value in context: `Restart the selected DAEMON.`
- Describe what the function does, not how the surrounding UI (picker,
  minibuffer, window layout) reacts to it.
- Sentence spacing: Emacs core conventionally uses two spaces after a
  sentence-ending period, paired with `sentence-end-double-space`; one space
  is equally common. Frestein prefers one space, so use one unless matching
  surrounding two-space text. External package code is the exception: keep
  its upstream style.

## Module READMEs

- Every local module has a `README.org` in Doom's module template shape:
  `#+title: :category module`, `#+subtitle`, `#+created`, then Description,
  Maintainers, Module flags, Packages, Hacks, TODO Changelog, Installation,
  Usage, Configuration, Troubleshooting, FAQ and Appendix.
  `doom/help-modules` and `doom/describe-module` are aliases for
  `doom/docs-module`, which opens these files.
- Start the file with `# -*- doom-docs -*-`. It opens the README in
  `doom-docs-mode` (plain Org otherwise), which enables Doom's docs links:
  - `package:` / `pkg:` for packages, `module:` for modules and flags
    (`[[module::tools lsp]]`, `[[module:+lsp]]`),
  - `var:`, `fns:`, `cmd:` for Elisp variables, functions and commands, and
    `M-x:` when telling the reader to run a command,
  - `mode:`, `major:`, `minor:`, `face:` for modes, major/minor modes and faces,
  - `kbd:` for key sequences (`<leader>` and `<help>` are expanded in
    `doom-docs-minor-mode`), `github:` for user handles, `repo:` for
    issue/PR/tag refs (needs a `.doom` file), `sh:` for shell commands.
  - The old `doom-package:`, `doom-module:`, `doom-user:`, `doom-ref:` and
    `doom-suggest-*:` forms are gone.
- `#+created` is the date of the module's first commit
  (`git log --follow --diff-filter=A --format=%ad --date=short -- <path>`).
- Take flags from the module's `init.el` entry and packages from
  `packages.el`; document package extras shipped by the same recipe as flags.
- Drop `#+since` for local modules. Do not use `doom-package:`,
  `doom-module:`, `doom-contrib-*` or `doom-report:` links, nor fuzzy links
  such as `[[:tools lsp]]`: they do not resolve locally and fail `org-lint`.
  Use plain text or real URLs instead.
- Maintainers reads `Maintained by Frestein.`

## Keybindings and evil-collection

- Register every `fr/<module>--init-map-h` on `doom-after-modules-config` with
  `:append`, so it runs after `evil-collection-init` and `evil-mode`.
- Keep `<mode>-mode-map` bindings inside `fr/<module>--init-map-h`. Do not bind
  mode maps from `after!` or `use-package :config`: the package may load before
  `evil-collection-init` and evil-collection will overwrite the keys.
- Use `add-hook! ... :append` for keybinding hooks instead of
  `add-hook ... 'append`.
- `add-hook!` is fine for a single hook and function too, including with
  `:append`, `:local` or `:depth`; `remove-hook!` supports `:local` but not
  `:depth`. Keep plain `add-hook`/`remove-hook` for computed hook names
  (`(intern ...)`).
- When a binding must live outside those functions, apply it after
  evil-collection: `evil-collection-setup-hook` (runs after evil-collection
  sets up a mode) or a mode hook with `:append`.
- Verify the effective binding in a real mode buffer with `key-binding`, not
  only in the mode's auxiliary keymap.

## Isolated eval

Use `emacs-batch-eval` for repository checks that do not need the live Emacs
daemon. It starts `emacs -Q --batch`, skips user init and config files,
disables auth sources and TRAMP, and needs no approval:

```sh
emacs-batch-eval -L . --eval '(+ 1 2)'
emacs-batch-eval -L path/to/module --ert path/to/test.el '^example-'
```

Use it for pure functions, module tests and ERT runs. It cannot reproduce the
full Doom environment; for live hooks, keybindings or loaded package state,
use live evaluation with approval as described below.

## Live Emacs safety

Follow `AGENTS.md` for live Emacs safety. Never signal the Emacs daemon,
keep `emacsclient --eval` calls short and local, run evaluations through
`emacsclient-eval`, and stop after a timeout. Potentially blocking or
side-effecting evaluations require explicit approval via `ask`; after
approval for an interactive evaluation, set
`EMACSCLIENT_EVAL_ALLOW_PROMPTS=1`. TRAMP operations require explicit
approval via `ask` and `EMACSCLIENT_EVAL_ALLOW_REMOTE=1`. After editing
configuration or Elisp, do not load the changes into the live daemon
without asking. When wrapping up, offer a targeted live eval through
`emacsclient-eval` after the user applies the changes (use `question`/`ask`
when available), including whether to revert changed live definitions or
state afterwards; do not present a restart as the only verification option.
If a debugging eval is approved, revert changed live definitions or state
afterwards unless asked to keep them.

## Verification

1. Tangle with `emacsclient` from the repository root, overriding the
   default `:tangle no`, then inspect the generated files:

   ```elisp
   (dolist (file '("home/dot_config/doom/config.org"
                   "home/dot_config/doom/overrides.org"))
     (let ((buf (find-file-noselect file)))
       (with-current-buffer buf
         (save-excursion
           (let ((org-babel-default-header-args
                  (cons (cons :tangle "yes")
                        (assq-delete-all :tangle org-babel-default-header-args))))
             (org-babel-tangle))))))
   ```

2. Check parentheses and exercise changed Elisp in the isolated sandbox or
   with targeted ERT tests. Do not byte-compile Doom configuration or module
   files: they are loaded fragments, not standalone packages, and isolated
   byte-compilation produces false warnings. Byte-compile only standalone
   Emacs packages in their dependency environment, such as an Eldev project.
   For every `add-hook!` form, confirm the function landed in the intended
   hook: `(memq #'fn (symbol-value 'hook))`.
3. Show `git diff` and ask the user to apply. Once the changes are applied,
   offer a targeted live evaluation of the changed forms, hooks or
   keybindings through `emacsclient-eval`, with the option to revert changed
   live definitions or state afterwards. Ask for `doom sync` or a restart
   only when required, such as `init.el`/`packages.el` changes or global state
   that a targeted eval cannot exercise.

## References

- `AGENTS.md`, `docs/externals.org`, `docs/chezmoi-watcher.org`.
- https://doomemacs.org/documentation/install/
