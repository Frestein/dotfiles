---
name: swayimg
description: >-
  Use when editing this repository's swayimg Lua config (init.lua), changing
  viewer/slideshow/gallery behaviour or bindings, or when the user mentions
  swayimg API, version-gated fields, deprecated calls or image viewer config.
---

# swayimg

The config lives in `~/.config/swayimg/init.lua`. Follow the `chezmoi` skill
for source-state rules; the user applies changes. The Lua API changes between
releases, so never guess a field or function name.

## Check the version first

Run `swayimg --version`, then use the matching upstream API definition:
https://github.com/artemsen/swayimg/blob/master/extra/swayimg.lua

The definitions carry `Since X.Y` annotations and `---@deprecated` tags:

- A field or function marked `Since 5.5`, `5.6` or `5.7` is unavailable on
  older releases. The installed version at the time of writing was 5.7.
- Deprecated calls list their replacement in the nearby `@see` tag.

The current config uses 5.7 APIs such as `viewer.on_scroll`,
`gallery.on_scroll` and `slideshow.autopos`.

## Config layout

- Global settings: `swayimg.mode`, `set_window_size`, `overlay`, `decoration`,
  `dnd_button`, `antialiasing`, `imagelist.*` and `text.*`.
- Mode sections are `swayimg.viewer.*`, `swayimg.slideshow.*` and
  `swayimg.gallery.*`. Slideshow inherits viewer, so apply shared image
  helpers to both modes as `apply_image_background()` does.
- Hooks include `on_window_resize`, `on_signal("USR1"/"USR2", ...)`, `on_key`,
  `on_scroll` and `on_image_change`. `bind_reset()` removes earlier bindings,
  so check for it before adding new ones.
- Colors are ARGB integers (`0xAARRGGBB`), sizes are pixels, `scale` is a
  number where `1.0` means 100%, and timeouts are seconds.
- Text overlay templates use `{name}`, `{sizehr}`, `{list.index}` and similar
  fields. Escape a literal brace as `{{`; a missing meta tag drops the whole
  template line.

## Deprecated API

Never introduce `viewer.switch_image` or `gallery.switch_image`; use
`viewer.open(dir)` and `gallery.select(dir)` instead. For other replacements,
read the `@see` tag in the upstream definition rather than relying on memory.

## Verification

1. Check Lua syntax only:

   ```sh
   luac -p "$(chezmoi source-path ~/.config/swayimg/init.lua)"
   ```

   This does not resolve swayimg API names.

2. `swayimg --version` does not load the config, and there is no headless API
   validator. Ask the user to run `swayimg -c <config> --verbose <image>` and
   report any errors, especially after using a version-gated field.
3. Show `git diff`, then ask the user to apply.

## References

- Upstream API: https://github.com/artemsen/swayimg/blob/master/extra/swayimg.lua
- Config search paths: https://github.com/artemsen/swayimg/blob/master/USAGE.md
