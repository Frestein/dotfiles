# Chezmoi conventions in this repository

This is supporting material for the `chezmoi` skill. Read it before renaming files, changing attributes, or writing templates.

## Layout

- `.chezmoiroot` contains `home`, so the git repository root holds documentation and metadata while chezmoi manages only `home/`.
- In this project the working directory is the repository root; chezmoi's source tree is `home/`. Paths below are relative to the repository root.

## Source-state attributes

| Source name            | Target                                           |
| ---------------------- | ------------------------------------------------ |
| `dot_gitconfig`        | `~/.gitconfig`                                   |
| `dot_config/nvim/`     | `~/.config/nvim/`                                |
| `private_config.toml`  | plain name, mode 0600/0700 on target             |
| `executable_script.sh` | plain name, executable bit set                   |
| `symlink_config`       | a symlink at the target                          |
| `create_`              | creates the file only if it is missing           |
| `modify_`              | patches an existing file instead of replacing it |
| `encrypted_config.asc` | decrypted on apply; never read its target        |
| `config.tmpl`          | Go template, `.tmpl` removed in the target       |
| `config.literal`       | copied verbatim, no template processing          |

`private_` is about filesystem permissions, not secrecy of the source file.

## Templates

- Chezmoi uses Go `text/template` with sprig functions.
- Common values: `.chezmoi.os`, `.chezmoi.hostname`, `.chezmoi.arch`, `.chezmoi.sourceDir`, `.chezmoi.sourceFile`, `.email`, `.github_user`.
- Platform branches: `{{- if eq .chezmoi.os "linux" }} ... {{ end }}`.
- To emit literal braces for a target format that also uses `{{ }}`: `{{ "{{" }}value{{ "}}" }}`.
- A source template may call secret backends (`gopass`, `secret`). Its rendered target must never be read.

## Generated file banners

A file rendered from a `.tmpl` source begins with a banner naming that source.
Use `.chezmoi.sourceFile` so the path stays correct after a rename:

```gotemplate
# Generated from {{ .chezmoi.sourceFile }} - do not edit directly.
```

Place the banner on the first line, after a shebang if the target has one, and follow it with a blank line.

A file tangled from a literate Org source names the Org document literally:
`.chezmoi.sourceFile` would point at the generated `.toml.tmpl` instead.

```gotemplate
# Generated from docs/externals.org - do not edit directly.
```

Adapt the comment syntax to the target format.

## Data files

Files in `home/.chezmoidata/` are merged into the root template data, not nested
under a key derived from the filename. To create a namespace, wrap the
contents in a top-level key:

```yaml
# home/.chezmoidata/fzf.yaml
fzf:
  colors:
    - "fg:#ebdbb2"
  common:
    - "--border='sharp'"
```

Use `.fzf.colors` in templates. Do not expect `.fzf` to exist just because
the file is named `fzf.yaml`.

## Template style

Prefer readable block form over putting an action and a value on one line:

```gotemplate
{{- range .fzf.common }}
    {{ . }}
{{- end }}
```

Avoid `{{ range .fzf.common }}    {{ . }}` followed by `{{ end }}`: the trim
markers keep the rendered output identical while making the source easier
to read.

Before changing a template, ask the user to save its rendered output; after
the change, ask the user to render it again and diff byte-for-byte. Only do
this for templates that do not call `gopass` or other secret backends. Keep
rendered output in `/tmp/opencode`, never in the conversation. The agent must
never run `chezmoi execute-template` itself.

## Externals

- `home/.chezmoiexternals/*.toml.tmpl` defines git repositories and archives pulled into the target.
- The user refreshes them with `chezmoi apply -R`; a plain apply may reuse the
  cache. Do not run that yourself.
- `docs/externals.org` is the literate source for these files. Edit the Org
  document, never the generated `.toml.tmpl` files: `org-babel-tangle`
  overwrites them.
- After changing a block, tangle, then check `git diff` and commit the Org
  source together with all regenerated `.toml.tmpl` files.

## Scripts

- `home/.chezmoiscripts/` files are named `run_[once_|onchange_][before_|after_]<order>-<name>.<ext>[.tmpl]`.
- `run_once_` runs one time; `run_onchange_` re-runs when the script content changes.

## Ignore rules

- `home/.chezmoiignore` patterns match target paths relative to `$HOME`; lines starting with `#` are comments.
- Ignored paths are kept out of source state: generated state, local-only files, and build noise such as `**/node_modules/` and `**/__pycache__/`.
- Treat an ignore entry as a warning about target content only when it exists to keep local or sensitive state out of the repository.

## Generated target-name aliases

Tracked encoded source configs in subdirectories whose target names are hidden
(such as `dot_luarc.json` or `dot_stylua.toml`) get ignored symlink aliases
next to them (`.luarc.json`, `.stylua.toml`). Run
`python3 scripts/worktree-links.py` in the main or linked checkout; rerun after
changing encoded config files. Only hidden target aliases are generated because
chezmoi ignores dotfiles in the source tree, while non-hidden aliases would be
treated as duplicate source entries. Aliases are derived artifacts and are
never committed.

## Protected local state

Protected source files are updated locally by `chezmoi-watcher.service` and
marked `skip-worktree` in the main worktree. Linked worktrees must not contain
them: run `python3 scripts/worktree-protect.py` in each linked worktree. It
removes the linked source copies and marks them `skip-worktree`; deployed
targets stay untouched. Never apply, re-add or stage protected targets from a
linked worktree.

## Worktree apply guard

The `~/.local/bin/chezmoi` shim guards `chezmoi --source <linked-worktree>
apply`. It allows only explicit targets, and refuses full applies,
scope-expanding flags, protected targets (including directories covering
protected sources), branches that do not contain the main worktree HEAD, and
main sources with local changes for the affected paths. Normal commands and
main-worktree applies delegate to the real binary.

## Gotchas

- `[diff] pager = "delta"` and `[merge] command = "nvim"` in `home/.chezmoi.toml.tmpl` can hang without a TTY — one more reason not to run chezmoi diff/status/apply.
- The target of `encrypted_quickmarks.asc` is `~/.config/qutebrowser/quickmarks`, not a file named `encrypted_*`.
- `chezmoi source-path` and `chezmoi managed` are metadata-only and safe.
  Never run `chezmoi execute-template`; ask the user to render non-secret
  templates when a before/after comparison is needed, and never render
  encrypted sources.
- Removing a source file leaves its deployed target in place: `chezmoi apply`
  updates and writes targets but does not delete them. Obtain explicit user
  approval through `question`/`ask` when available before removing the
  obsolete target, and remove only that target.
