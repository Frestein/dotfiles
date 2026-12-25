---
name: hyprland
description: >-
  Use when editing Hyprland configuration, adding or debugging keybinds and
  submaps, inspecting runtime state with hyprctl or hyprctl repl, or when the
  user mentions hyprland.lua, hl.bind, submap, hyprctl, or Hyprland keybind
  behaviour. Also use for hyprlock.conf, hypridle.conf, hyprpaper.conf,
  hyprsunset.conf, hyprtoolkit.conf, Waybar config.jsonc and style.css.
---

# Hyprland

Compositor config is Lua: `~/.config/hypr/hyprland.lua` with the `hl.*` API.
Split configs use Lua `require("...")`; there is no `source=` keyword.

Hyprlang is no longer used for the compositor config. It remains a library
used by other tools in the ecosystem (`hyprlock.conf`, `hypridle.conf`,
`hyprpaper.conf`, and similar). Syntax such as `$VAR`, `# hyprlang if`, or
`{{a + b}}` belongs to those tools' configs, not to Hyprland itself.

## Before editing

- Check `hyprctl version` when behaviour is unclear.
- Follow the `chezmoi` skill for source-state rules and ask the user to
  apply changes.
- Validate the source with the project's tools before applying it. At minimum,
  check Lua syntax and formatting:

  ```sh
  luac -p <config.lua>
  stylua --config-path <project-stylua.toml> --check <config.lua>
  ```

## Keybinds

```lua
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("firefox"))
hl.bind("SUPER + X", function()
  hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
end)
```

- Binds execute top to bottom in registration order. Multiple binds on the
  same key all run; use one Lua function when you need ordered side effects.
  Check for duplicates before adding a bind, especially inside submaps.
- **Key names are case-insensitive.** `s` and `S` refer to the same key; the
  shift modifier must be written explicitly as `SHIFT + S`. Binding both `s`
  and `S` in one submap makes a single keypress run both handlers.
- Use `wev` to discover a keysym, or `code:<keycode>` to bind a keycode.
- `hl.unbind("...")` is case-sensitive and must match the exact string used in
  `hl.bind`.
- Keyboard layouts: by default binds use the first configured layout. Set
  `resolve_binds_by_sym = 1` to match the typed symbol instead. Keys must be
  reachable without modifiers (for example AZERTY digits); use keycodes or
  generic key names for such layouts.
- Conditions inside `hl.bind(...)` arguments are evaluated once at config load
  time. Wrap runtime-dependent logic in a function instead.
- Bind callbacks run on the compositor event loop and must not block. Avoid
  `io.popen`, network I/O, clipboard tools (`wl-paste`, `xclip`), sleeps, and
  other long-running work. Use `hl.dsp.exec_cmd(...)` for external commands;
  bound any unavoidable probe with `timeout`.
- Useful flags: `locked`, `repeating`, `release`, `submap_universal`,
  `transparent`, `auto_consuming`, `non_consuming`, `description`, `mouse`.

## Submaps

```lua
hl.bind("ALT + R", hl.dsp.submap("resize"))
hl.define_submap("resize", "reset", function()
  hl.bind("right", hl.dsp.window.resize({ x = 10, y = 0, relative = true }), { repeating = true })
  hl.bind("catchall", hl.dsp.submap("reset"))
end)
```

- The second argument of `hl.define_submap` is a fallback submap used after a
  bound key runs; `"reset"` returns to the global map.
- Always provide a way out: `Escape` / `reset`, or `catchall` for unknown keys.
- Submaps can be nested; define children inside the parent's function.
- `{ submap_universal = true }` keeps a bind active in every submap.
- If stuck in a submap:
  `hyprctl dispatch 'hl.dsp.submap("reset")'`. Add `--instance <id>` when
  several Hyprland instances are running.

## hyprctl

- `hyprctl repl` starts an interactive Lua REPL; `hyprctl repl '<code>'`
  evaluates a string and prints the result through `tostring()`. Exit with
  Ctrl+D. Probe live state instead of guessing:

  ```sh
  hyprctl repl 'hl.get_active_window().class'
  hyprctl repl
  > for i, w in pairs(hl.get_windows()) do print(i, w.class) end
  ```

- `hyprctl eval '<lua>'` executes Lua and returns `ok` or the error.
  `hyprctl dispatch '<call>'` is shorthand for `eval 'hl.dispatch(...)'`.
- `hyprctl reload` reloads the config. `reload full-reset` recreates the whole
  config context; use it only when necessary.
- Info commands: `binds`, `submap`, `configerrors`,
  `getoption <section.option>`, `clients`, `activewindow`, `workspaces`,
  `monitors`, `version`, `rollinglog`.
- Flags: `-j` for JSON output, `--instance <id>` to select an instance,
  `-r` to force a state refresh after changes. `--batch 'cmd1; cmd2'` groups
  control calls; semicolons inside individual Lua commands must be escaped,
  on top of shell escaping.
- Calls are dispatched synchronously: spamming hyprctl slows the compositor.
  Prefer `--batch` and limit info calls. For live events use the event API,
  not polling.

## Ecosystem configs

Companion configs live in `~/.config/hypr/`. They use hyprlang, not Lua:
`$VAR`, `source =` and `{}` blocks belong here, not in `hyprland.lua`.

| Config             | Purpose                                                        |
| ------------------ | -------------------------------------------------------------- |
| `hyprlock.conf`    | Lock screen widgets; `source` pulls theme variables            |
| `hypridle.conf`    | Idle listeners with `timeout`, `on-timeout`, `on-resume`       |
| `hyprpaper.conf`   | Wallpaper daemon; `ipc = on` enables `hyprctl hyprpaper` calls |
| `hyprsunset.conf`  | Time-based color-temperature profiles                          |
| `hyprtoolkit.conf` | Toolkit colors                                                 |

- `hyprlock.conf` supports `cmd[update:<ms>]` in label text; reuse theme
  variables with `source`. hyprlock reads the file on launch — restart it.
- `hypridle.conf` is normally run by `hypridle.service`; restart that service
  after edits. `listener` blocks may also set `condition_cmd` and
  `condition_retry`.
- `hyprpaper.conf` only enables IPC and disables the splash; wallpapers are
  set through `hyprctl hyprpaper ...`. Check `hyprpaper --help` for flags.
- `hyprsunset.conf` and `hyprtoolkit.conf` are read at startup; restart the
  matching daemon after a change.

### Waybar

Waybar config lives in `~/.config/waybar/`. `config.jsonc` is JSONC with
comments and a `$schema` header; `style.css`, `themes/`, `modules/` and
`scripts/` live beside it. `executable_` in a source name sets the bit.

- Module names in `modules-left` / `modules-center` / `modules-right` must
  have matching `custom/<name>` blocks. Keep the schema URL when editing.
- `reload_style_on_change: true` reloads CSS automatically. `killall -SIGUSR2
waybar` reloads the config; `SIGUSR1` toggles visibility by default and can
  be remapped with `on-sigusr1`.
- Plain `jq` rejects the comments in JSONC. Validate with a JSONC-aware tool
  or the editor, then check the bar visually after reload.
- Read `references/waybar.md` before editing layout, CSS, group drawers,
  tooltips, click commands or icons: it covers repaint/damage clipping, drawer
  direction, Pango escaping, the `LESS=-F` pager guard, mixed icon families and
  24px slots, and headless verification.

## Verification checklist

1. `luac -p <config>` and `stylua --config-path <project stylua.toml> --check <config>`.
2. Review the diff for duplicate keys within the same submap before applying.
3. Apply the config using the project's workflow, then `hyprctl reload`.
4. After reload: `hyprctl configerrors`, `hyprctl binds -j`, `hyprctl submap`,
   and `hyprctl repl` probes for runtime values.
5. For ecosystem configs, restart the matching daemon (`hyprlock`,
   `hypridle.service`, `hyprpaper`, `hyprsunset`) and reload waybar with
   `SIGUSR2`; verify visually or with the tool's own logs.

## References

Official wiki (raw markdown):

- Binds: https://raw.githubusercontent.com/hyprwm/hyprland-wiki/main/content/configuring/core/binds/_index.md
- Bind flags: https://raw.githubusercontent.com/hyprwm/hyprland-wiki/main/content/configuring/core/binds/flags.md
- Submaps: https://raw.githubusercontent.com/hyprwm/hyprland-wiki/main/content/configuring/core/binds/submaps.md
- Keyboard layouts: https://raw.githubusercontent.com/hyprwm/hyprland-wiki/main/content/configuring/core/binds/keyboard-layouts.md
- Using hyprctl: https://raw.githubusercontent.com/hyprwm/hyprland-wiki/main/content/configuring/core/advanced-configuration/using-hyprctl.md
- hyprlang (other ecosystem tools): https://raw.githubusercontent.com/hyprwm/hyprland-wiki/main/content/hypr-ecosystem/dev/hyprlang.md
