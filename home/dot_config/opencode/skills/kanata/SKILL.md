---
name: kanata
description: >-
  Use when editing this repository's kanata keyboard config — kanata.kbd,
  defsrc/deflayermap/deftemplate/defalias, layers, tap-hold actions or game
  layer switching — or when the user mentions kanata config validation and
  keyboard remapping.
---

# kanata

The config lives in `~/.config/kanata/`; follow the `chezmoi` skill for
source-state rules; the user applies changes. Describe structure and
validation instead of documenting user-specific keybindings in prose.

## Paths

- `~/.config/kanata/kanata.kbd`

The `game` layer is switched by `~/.config/hypr/scripts/game-focus.py` over
Kanata's TCP control port (`127.0.0.1:10000`); there is no separate
class-to-layer switcher config.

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
- `kanata.service` runs kanata with its TCP control port enabled. Use the
  `systemd` skill for changes to that unit; game-focus switches to `game` when
  a game window is focused and back to `base` when focus leaves the game.

## Verification

1. Validate the config and exit:

   ```sh
   kanata --check -c "$(chezmoi source-path ~/.config/kanata/kanata.kbd)"
   ```

   Installed version at the time of writing was 1.12.0; check
   `kanata --version` when behavior differs.

2. Show `git diff`, then ask the user to apply and restart `kanata.service`.
   A live keymapper needs a restart, not a reload.

## References

- https://github.com/jtroo/kanata/blob/main/docs/config.adoc
- The `systemd` and `hyprland` skills for the surrounding session setup.
