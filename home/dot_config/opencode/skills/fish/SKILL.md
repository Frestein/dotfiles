---
name: fish
description: >-
  Use when editing this repository's fish shell configuration — config.fish,
  conf.d fragments, functions, completions, themes or the fzf template — or
  when the user mentions fish abbreviations, binds, oh-my-posh in fish, or the
  `private_fish` source directory.
---

# Fish

The source is `home/dot_config/private_fish/` and it deploys to
`~/.config/fish/`. The `private_` prefix only sets target permissions; it does
not mark secrets. Follow the `chezmoi` skill for source-state rules; the user
applies changes.

## Path map

| Target                                   | Source                                                                  |
| ---------------------------------------- | ----------------------------------------------------------------------- |
| `~/.config/fish/config.fish`             | `home/dot_config/private_fish/config.fish`                              |
| `~/.config/fish/conf.d/<name>.fish`      | `home/dot_config/private_fish/conf.d/<name>.fish`                       |
| `~/.config/fish/functions/<name>.fish`   | `home/dot_config/private_fish/functions/<name>.fish`                    |
| `~/.config/fish/completions/<name>.fish` | `home/dot_config/private_fish/completions/<name>.fish`                  |
| `~/.config/fish/themes/<name>.theme`     | `home/dot_config/private_fish/themes/<name>.theme`                      |
| `~/.config/fish/conf.d/25-fzf-conf.fish` | `home/dot_config/private_fish/conf.d/25-fzf-conf.fish.tmpl` (generated) |

## Conventions

- Fish syntax is not POSIX shell: use `set -gx`, `set -q ...; or ...`,
  `status is-interactive; or exit`, `type -q`, `abbr -a` and `bind`. Do not
  translate fragments to bash-style `export` or `[[ ... ]]`.
- `conf.d` files run in lexical order. Keep the numeric prefixes: `00-path`
  sets XDG variables and PATH, `01-omp` starts oh-my-posh, `02-init` wires
  zoxide/atuin/fzf/batpipe, `10-abbrs` and `11-binds` define interactive
  shortcuts, `30-done` configures the `done` notifier.
- Most fragments start with `status is-interactive; or exit`. Keep that guard
  when adding non-interactive-safe setup.
- `25-fzf-conf.fish.tmpl` is a chezmoi template; edit the `.tmpl` or the fzf
  data, never the deployed `.fish`. See the `fzf` skill for option syntax.
- `functions/` holds autoloaded functions (one file per function, matching the
  function name). `completions/` and `themes/` follow the same one-file rule.

## Verification

1. Syntax-check every changed fragment with `fish -n <file>`; it parses
   without executing commands.
2. Show `git diff` and ask the user to apply. Most changes need a new shell or
   `source ~/.config/fish/config.fish` to take effect; the agent cannot type
   into the user's shell.

## References

- The `fzf`, `chezmoi` and `opencode` skills for overlapping configuration.
