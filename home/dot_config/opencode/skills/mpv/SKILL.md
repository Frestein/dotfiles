---
name: mpv
description: >-
  Use when editing this repository's mpv configuration — mpv.conf, input.conf,
  script-opts, local scripts or the shaders symlink — or when the user mentions
  mpv profiles, uosc, yt-dlp cookies for mpv, or mpv watch history. Covers the
  boundary with yt-dlp and qutebrowser.
---

# mpv

The config lives in `~/.config/mpv/`. Follow the `chezmoi` skill for
source-state rules; the user applies changes. Most scripts, fonts and shaders
are externals declared in `docs/externals.org`.

## Paths

- `~/.config/mpv/mpv.conf`
- `~/.config/mpv/input.conf`
- `~/.config/mpv/script-opts/<name>.conf`
- `~/.config/mpv/scripts/<name>.lua` (local scripts only)
- `~/.config/mpv/shaders` (chezmoi symlink)
- `~/.config/mpv/scripts/*`, `~/.config/mpv/fonts/` (externals from
  `docs/externals.org`)

## Local state — never read

Follow `AGENTS.md`: do not read `watch_history.jsonl` or the watch-later
directory. `save-watch-history = yes` and
`write-filename-in-watch-later-config = yes` in `mpv.conf` are deliberate;
do not disable them to "clean up" state.

## Config conventions

- `mpv.conf` uses banner comments to separate Video, Audio, Subtitles, Player,
  Screenshots, Other and Profiles. Keep that layout. Options above the first
  `[profile]` are global; profiles may use `profile-cond` and `input-commands`.
- `~~/` in paths means the mpv config directory; `~/` means home. Do not
  replace one with the other when moving settings between files.
- `input.conf` starts with `ignore` lines that unbind inherited script keys.
  Key chains may be scoped with `{video}`, `{audio}` or `{image}`; chained
  commands are separated by `;`. A trailing `#!` comment becomes a uosc menu
  label.
- `script-opts/<script>.conf` is named after the script. Current files include
  `uosc.conf` (UI), `recent.conf` (history/watch-later), `sponsorblock.conf`,
  `thumbfast.conf`, `playlist_view.conf`, `gallery_worker.conf`, `M_x.conf`,
  `autoload.conf`, `auto_save_state.conf` and `which_key.conf`.
- `delete-current-file.lua`, `shader-profiles.lua` and `which-key.lua` are local
  scripts in `scripts/`. `shader-profiles.lua` persists manual shader presets
  per playlist/directory in `~/.local/state/mpv/shader-profiles.json` and sets
  `user-data/shader-profile`; the `[fsrcnnx]` and `[fsr]` auto profiles apply
  only while that value is `auto`. `which-key.lua` reads multi-key sequences
  from `input-bindings` and shows available continuations while a prefix is
  pending; it uses the `layout-bindings` keymap to accept both layouts but
  always displays canonical English keys. It ignores script-owned runtime
  bindings (uosc menus/prompts, etc.) and refreshes bindings on
  `input-bindings` changes and when opening the top-level overview. It follows
  `uosc.conf` menu metrics and colors when uosc is present, falls back to
  mpv's OSD style options otherwise, and adapts columns to the window width.
  Panel background opacity follows uosc `opacity.timeline` (0.9 fallback);
  keycap backgrounds stay opaque. Text-width estimates are calibrated for
  Noto Sans (fontconfig `sans-serif`) and approximate bold widths. The prefix
  block width follows the pressed key, and the panel height is clamped so
  small option sets still fit. `idle_delay` mirrors Emacs
  `which-key-idle-delay`; `idle_secondary_delay` applies after the first popup
  in a nested sequence; `timeout=0` disables auto-hide. The script exposes a
  `show-top-level` script binding for an overview of all active bindings.
  Everything else comes from externals; change `docs/externals.org`, never the
  deployed script or font files. Ask the user to refresh them with
  `chezmoi apply -R`.
- Streaming gets cookies from `~/.config/yt-dlp/config`; `ytdl-raw-options`
  only keeps `mark-watched` and restricts subtitle languages with
  `sub-langs=en.*,ru`. A restrictive `ytdl-format` selects the streams. Keep
  the qutebrowser profile path in sync between `~/.config/yt-dlp/config` and
  `CONFIG_BROWSER` in `~/.config/yt-x/config`; see the `yt-dlp` and
  `qutebrowser` skills.

## Verification

1. Parse the config without playing a file:

   ```sh
   mpv --config-dir="$(chezmoi source-path ~/.config/mpv)" --show-profile=image
   ```

2. Show `git diff`, then ask the user to apply and reload the running mpv
   instance (many options require a restart, not a runtime change).

## References

- `docs/externals.org` (MPV section) for external scripts and fonts.
- https://mpv.io/manual/master/ — options, profiles, input.conf, script-opts.
