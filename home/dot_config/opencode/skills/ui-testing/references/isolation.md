# Isolating test environments

## Separate paths and state

Create a unique per-task directory under `/tmp/opencode` (see the global
Scratch space rules). Inside it, use private directories for tests:

```sh
task=$(mktemp -d "/tmp/opencode/ui-${OPENCODE_SESSION_ID:-agent}-XXXXXX")
mkdir -p "$task/home" "$task/config" "$task/runtime" "$task/cache"
chmod 700 "$task/runtime"
```

Point test processes at the isolated values rather than the live session:

- `HOME="$task/home"`
- `XDG_CONFIG_HOME="$task/config"`
- `XDG_CACHE_HOME="$task/cache"`
- `XDG_RUNTIME_DIR="$task/runtime"` for a nested compositor/display
- a test-only `WAYLAND_DISPLAY` or `DISPLAY` when using an isolated compositor
- a private D-Bus session (`dbus-run-session`) when the app needs a session bus

Do not inherit a live `WAYLAND_DISPLAY` into a test that is supposed to be
isolated; verify the display/socket belongs to the test task.

## Ports, profiles, and cleanup

- Bind local test servers to `127.0.0.1` with an available port; avoid fixed
  ports that another concurrent agent may already use.
- Use temporary browser profiles and remove them with the task directory.
- Stop test processes and servers in a `finally`/`trap` cleanup path; never
  leave stray processes holding the display or ports. In shell tests, put
  cleanup inside `trap 'kill "$pid" 2>/dev/null || true' EXIT` instead of a
  standalone `kill` command, which matches the `kill *` ask policy; only
  signal PIDs started by the test itself.
- Do not touch another session's `/tmp/opencode` directory.

## When isolation is incomplete

If a test still requires the user's compositor, hardware, GPU, audio device,
or visible UI, stop before launching it. Ask the user what to run and wait for
their result instead of borrowing the active session.
