---
name: mpv
description: >-
  Use when editing this repository's mpv configuration — mpv.conf, input.conf,
  script-opts, local scripts or the shaders symlink — or when the user mentions
  mpv profiles, uosc, yt-dlp cookies for mpv, or mpv watch history. Covers the
  boundary with yt-dlp and qutebrowser.
---

# mpv

The config lives in `home/dot_config/mpv/` and deploys to `~/.config/mpv/`.
Follow the `chezmoi` skill for source-state rules; the user applies changes.
Most scripts, fonts and shaders are externals declared in `docs/externals.org`.

## Path map

| Target                                            | Source                                                              |
| ------------------------------------------------- | ------------------------------------------------------------------- |
| `~/.config/mpv/mpv.conf`                          | `home/dot_config/mpv/mpv.conf`                                      |
| `~/.config/mpv/input.conf`                        | `home/dot_config/mpv/input.conf`                                    |
| `~/.config/mpv/script-opts/<name>.conf`           | `home/dot_config/mpv/script-opts/<name>.conf`                       |
| `~/.config/mpv/scripts/<name>.lua`                | `home/dot_config/mpv/scripts/<name>.lua` (local scripts only)       |
| `~/.config/mpv/shaders`                           | `home/dot_config/mpv/symlink_shaders` (chezmoi symlink)             |
| `~/.config/mpv/scripts/*`, `~/.config/mpv/fonts/` | `docs/externals.org` (tangled to `.chezmoiexternals/mpv.toml.tmpl`) |

## Local state — never read

`watch_history.jsonl` and files under the watch-later directory contain the
list of played files. Ask the user for metadata (file size, line count) instead
of opening them. `save-watch-history = yes` and
`write-filename-in-watch-later-config = yes` in `mpv.conf` are deliberate; do
not disable them to "clean up" state.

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
  `autoload.conf` and `auto_save_state.conf`.
- `delete-current-file.lua` is the only local script in `scripts/`. Everything
  else comes from externals; change `docs/externals.org`, never the deployed
  script or font files. Refresh them with `chezmoi apply -R`.
- Streaming uses `ytdl-raw-options = cookies-from-browser=chromium:~/.local/share/qutebrowser`
  and a restrictive `ytdl-format`. Keep the qutebrowser path in sync with the
  browser profile; see the `yt-dlp` and `qutebrowser` skills. `yt-dlp` options
  in `home/dot_config/yt-dlp/config` and `CONFIG_BROWSER` in
  `home/dot_config/yt-x/config.tmpl` use the same pattern. Edit the yt-x
  template, not its generated `config`.

## Verification

1. Parse the config without playing a file:
   `mpv --config-dir=home/dot_config/mpv --show-profile=image`.
2. Check command-line syntax with `mpv -n <args>`; it performs syntax checking
   without executing commands.
3. Show `git diff`, then ask the user to apply and reload the running mpv
   instance (many options require a restart, not a runtime change).

## References

- `docs/externals.org` (MPV section) for external scripts and fonts.
- https://mpv.io/manual/master/ — options, profiles, input.conf, script-opts.
