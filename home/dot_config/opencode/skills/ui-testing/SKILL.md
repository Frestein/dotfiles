---
name: UI testing
description: >-
  Use when testing or verifying a user interface, desktop app, browser UI, or
  visual interaction, so tests run without taking over the user's active
  desktop. Triggers include "проверь интерфейс", "протестируй UI", "UI test",
  "тест интерфейса", "проверь окно", and "UI verification".
---

# UI testing

Test interfaces without touching the user's active display, windows, focus, or
workspace. A test session must not make the user's screen flicker or steal
input.

## Hard rules

- Never open or drive a test GUI on the active desktop session. Do not change
  focus, windows, workspaces, monitors, or layouts; do not use `wtype`,
  `ydotool`, `xdotool`, `wmctrl`, or `hyprctl dispatch` against the live
  session.
- Do not add, remove, or resize real outputs (`hyprctl output ...`) for tests.
- Do not capture the live screen with `grim`, `slurp`, `grimblast`, `import`,
  or similar. Ask the user for screenshots and treat them as user-provided.
- If an isolated headless environment is unavailable or the test needs the
  real desktop, stop and ask the user through `question` when available (or
  plain text), give exact steps and expected output, and wait for their reply.

## Choose an isolated path

1. **Web and Firefox/Tridactyl UI:** use headless Firefox with Marionette and a
   temporary profile plus local HTTP fixtures. Follow the recipe in
   `home/dot_config/opencode/skills/firefox/references/testing.md`. Use a
   headless browser or local renderer for HTML/CSS checks; never launch a
   visible browser window.
2. **Emacs UI and configuration:** use `emacs-batch-eval` or `emacs -Q --batch`
   for isolated evaluation. Do not move the selected window or drive the live
   daemon; ask the user for live UI checks when a real frame is required.
3. **HTML/CSS/SVG mockups:** render both states locally with the same renderer
   and viewport; see `visual-examples` and `visual-diff`.
4. **Native Wayland/X11/Hyprland apps:** only inside an isolated headless or
   nested compositor with private `HOME`, `XDG_CONFIG_HOME`, `XDG_RUNTIME_DIR`,
   `WAYLAND_DISPLAY`/`DISPLAY`, and D-Bus. See
   [references/wayland-desktop.md](references/wayland-desktop.md) and
   [references/isolation.md](references/isolation.md). Do not install new
   compositor packages without user approval.
5. **Hyprland configuration checks:** use `Hyprland --verify-config` for static
   validation; leave live reload and visual confirmation to the user.

## Working with the user

- Explain briefly why a live test is needed and what the user should run.
- Ask one clear question, wait, then use the reported result; do not assume it
  passed.
- Report what was actually executed, exit statuses, and what stayed unverified.
- Keep temporary test data in a unique per-task directory under `/tmp/opencode`
  and remove it when done, following the global Scratch space rules.
