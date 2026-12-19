# Capturing before and after

## Keep the state comparable

Capture both images with the same tool, window or viewport size, scale factor,
theme, zoom level, content, and starting state. Record anything that cannot be
made identical.

- Capture the before image before editing or reloading the change.
- Do not reuse an old screenshot if the window size, theme, content, or
  version differs from the after state.
- If a valid baseline is missing, ask the user for it or use a clean isolated
  checkout/worktree; do not reconstruct a fake baseline.

## Local capture options

Use the tool that matches what is being checked:

- Wayland/Hyprland UI: `grim`, `slurp`, or `grimblast` for a region or window;
  crop to the relevant app or element.
- X11 or generic region capture: ImageMagick `import` if available.
- Running apps that expose a screenshot mechanism: use the app's own local
  screenshot command; avoid moving or closing the user's windows.
- HTML/CSS/SVG mockups: render both before and after with the same local
  renderer and viewport dimensions, using real fonts and data. Keep the source
  file beside each PNG.
- If live capture would disturb the user's screen or is unavailable, ask the
  user for the before/after screenshots and note that they are user-provided.

Do not upload captures to public image hosts. Save them in a unique per-task
directory under `/tmp/opencode` unless the user requests a project path.

## File checks

Before comparing, verify that both files exist, are readable images, and have
the expected dimensions:

```sh
magick identify before.png after.png
```

If dimensions differ, fix the capture state instead of comparing mismatched
images.
