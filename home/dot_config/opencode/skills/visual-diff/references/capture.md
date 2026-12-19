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

- Do not capture the user's active desktop from an agent session (no `grim`,
  `slurp`, `grimblast`, `import`, or other screenshot tools against the live
  session). For a live UI change, ask the user to capture before/after
  screenshots through `question` or plain text and wait; mark them as
  user-provided.
- HTML/CSS/SVG mockups: render both before and after with the same local
  renderer and viewport dimensions, using real fonts and data. Keep the source
  file beside each PNG.
- An isolated headless application session may capture only inside that
  isolated environment when a local capture tool is already available; follow
  the `ui-testing` skill.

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
