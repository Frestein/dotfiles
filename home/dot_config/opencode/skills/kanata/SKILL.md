---
name: kanata
description: >-
  Use when editing this repository's kanata keyboard config — kanata.kbd,
  defsrc/deflayermap/deftemplate/defalias, layers, tap-hold actions or the
  kanata-switcher class-to-layer map — or when the user mentions kanata config
  validation and keyboard remapping.
---

# kanata

The config lives in `home/dot_config/kanata/` and deploys to
`~/.config/kanata/`. Follow the `chezmoi` skill for source-state rules; the
user applies changes. Describe structure and validation instead of documenting
user-specific keybindings in prose.

## Path map

| Target                                                           | Source                                                                 |
| ---------------------------------------------------------------- | ---------------------------------------------------------------------- |
| `~/.config/kanata/kanata.kbd`                                    | `home/dot_config/kanata/kanata.kbd`                                    |
| `~/.config/kanata/kanata-switcher.json`                          | `home/dot_config/kanata/kanata-switcher.json`                          |
| `~/.config/systemd/user/kanata-switcher.service.d/override.conf` | `home/dot_config/systemd/user/kanata-switcher.service.d/override.conf` |

## Config structure

- `defcfg` sets global behavior such as `process-unmapped-keys`; `defsrc`
  lists physical keys in a fixed grid. Keep the column alignment when adding
  keys, since it is how the grid stays readable.
- `defvar` holds timing constants and reusable key lists (`$tap-time`,
  `$left-hand-keys`). Reference variables instead of repeating literals.
- `deffakekeys` names synthetic keys, while `deftemplate` defines a
  parameterized snippet instantiated with `template-expand`.
- `defalias` maps aliases to actions (`tap-hold-release-keys`, `multi`,
  `layer-switch`, `on-idle-fakekey`). Layers are declared with `deflayermap`;
  `transparent` and `game` are real layers, not placeholders.
- `kanata-switcher.json` maps window-class regexes to layer names. The entry
  marked `default` is the fallback; keep class strings as regexes.
- `kanata.service` runs kanata with a TCP port, and the switcher unit override
  orders it after the graphical session. Use the `systemd` skill for changes
  to those units.

## Verification

1. `kanata --check -c home/dot_config/kanata/kanata.kbd` validates the config
   and exits. Installed version at the time of writing was 1.12.0; check
   `kanata --version` when behavior differs.
2. Show `git diff`, then ask the user to apply and restart `kanata.service`.
   A live keymapper needs a restart, not a reload.

## References

- https://github.com/jtroo/kanata/blob/main/docs/config.adoc
- The `systemd` and `hyprland` skills for the surrounding session setup.
