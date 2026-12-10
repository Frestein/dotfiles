# Testing Yazi plugins

## Unit tests with a mock harness

Yazi plugins are plain Lua modules, so most logic can be tested with the
standard `lua` interpreter. Provide the globals that Yazi normally injects
before loading `main.lua`:

- `ya.sync` should call the function with a shared state table;
- `cx.active.current` should expose `cwd` and `hovered`;
- `cx.active.selected` should be a table with `__len` and `__pairs`;
- `fs` should implement the calls used by the plugin;
- `Command` should be callable and return objects with `arg`, `stdin`,
  `output`, and `spawn` methods;
- `Url` should be callable and return objects with `has_root`, `parent`, and
  `join`.

Load the plugin with `dofile` and call `M:entry({ args = { ... } })` directly.
Keep the harness in `tests/main_test.lua` and a small runner in
`tests/run.sh`:

```sh
#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
: "${LUA:=lua}"
"$LUA" tests/main_test.lua
```

Use `LUA` to select a different Lua 5.4 binary. The tests should cover the
plugin's state transitions, error paths, and any format or MIME selection
logic.

## Integration tests

Yazi needs a terminal. A plain pipe is not enough, but `script` or `expect`
can allocate a pseudo-terminal.

1. Create an isolated config directory:

   ```text
   yazi-it/
     config/
       init.lua
       keymap.toml
       plugins/
         <name>.yazi/ -> plugin checkout
     data/
       input.bin
     bin/
       wl-copy
       wl-paste
   ```

2. Point Yazi at the isolated config and state:

   ```sh
   export TMP="${TMPDIR:-/tmp}/yazi-it"
   YAZI_CONFIG_HOME="$TMP/config"
   XDG_STATE_HOME="$TMP/state"
   YAZI_LOG=debug
   PATH="$TMP/bin:$PATH"
   ```

3. Replace `wl-copy` and `wl-paste` with test doubles. For example,
   `wl-copy` can record its arguments and stdin:

   ```sh
   #!/bin/sh
   printf '%s\n' "$@" > $TMP/wl-copy-args.txt
   cat > $TMP/wl-copy-data.bin
   ```

   `wl-paste` can answer `--list-types` and `--type MIME` from fixture
   files. This keeps the real clipboard untouched.

4. Drive the UI with delays. Set `KEYS` to the binding under test:

   ```sh
   ( sleep 3; printf '%s' "$KEYS"; sleep 2; printf 'q' ) |
     timeout 15 script -q -c \
       "stty rows 40 cols 120; YAZI_CONFIG_HOME=$TMP/config \
        XDG_STATE_HOME=$TMP/state YAZI_LOG=debug \
        PATH=$TMP/bin:/usr/bin yazi $TMP/data" \
       /dev/null
   ```

   If a task is still running, `q` opens a confirmation prompt; send `y` to
   confirm or wait for the task to finish.

5. Assert the results:
   - `wl-copy-args.txt` contains the expected arguments;
   - `wl-copy-data.bin` matches the source fixture byte-for-byte;
   - a file written by the plugin matches the clipboard fixture;
   - `$XDG_STATE_HOME/yazi/yazi.log` has no plugin errors.

Use `cmp` for byte comparisons and `rg` for log errors. Keep fixtures small
so failures are easy to inspect.
