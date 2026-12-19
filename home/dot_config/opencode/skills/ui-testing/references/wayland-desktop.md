# Wayland and desktop isolation

The goal is a test compositor and application environment that shares nothing
with the user's active desktop session.

## Hyprland specifics

- Current Hyprland does not provide a simple `Hyprland --headless` mode.
- `hyprctl output create headless` creates a virtual output inside the already
  running Hyprland session and changes its monitor layout. Never use it for an
  agent test on the user's session.
- `Hyprland --verify-config -c <config>` is safe for syntax/config checks.
- A nested Hyprland can be launched inside a separate headless Wayland
  compositor, but only when that compositor is already available and the whole
  session uses private `HOME`, `XDG_*`, socket, and D-Bus values.

## Available local approaches without new packages

- Headless Firefox and Marionette for Firefox/Tridactyl/web UI.
- Local renderers (`rsvg-convert`, ImageMagick, Python PIL/matplotlib) for HTML,
  SVG, and generated previews.
- Batch Emacs for isolated Lisp/config evaluation.
- If a native app needs a real Wayland or X11 compositor and none is isolated,
  do not run it on the user's display. Ask the user to run the check and report
  the result.

## Possible future isolated backends

These are not installed on this machine; do not install them without approval:

- Weston with `--backend=headless-backend.so` or Sway with a headless backend
  for generic Wayland applications.
- Xvfb or `xvfb-run` for X11 applications.
- WayDriver for GTK applications with an isolated headless Mutter, AT-SPI,
  private D-Bus, and screenshots.

Never kill or reconfigure the user's running compositor, display manager, or
session buses to create a test environment.
