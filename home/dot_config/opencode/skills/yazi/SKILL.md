---
name: yazi
description: >-
  Use when working with Yazi configuration or plugins: yazi.toml,
  keymap.toml, init.lua, `ya pkg`, `ya.sync`, `cx`, `Command`, `fs`,
  `wl-paste`/`wl-copy`, MIME-aware clipboard, `YAZI_CONFIG_HOME`, and
  Yazi plugin tests. Covers installation, the `y` shell wrapper, keymaps,
  plugin API gotchas, and headless integration checks.
---

# Yazi

Yazi is a terminal file manager with a Lua plugin API. This skill covers
day-to-day configuration and plugin development.

## Installation and shell wrapper

Install `yazi` and `ya` from the same release. Helper tools enable previews
and search: `file`, `ffmpeg`, `7-Zip`, `jq`, `poppler`, `fd`, `ripgrep`,
`fzf`, `zoxide`, and ImageMagick.

To make the shell follow Yazi's final directory, define a wrapper that passes
`--cwd-file` and `cd`s after Yazi exits. The canonical implementations for
bash, fish, nushell, PowerShell and POSIX shells are in the
[quick-start documentation](https://yazi-rs.github.io/docs/quick-start).

## Configuration

Yazi reads `yazi.toml`, `keymap.toml`, `init.lua`, and `vfs.toml` from
`~/.config/yazi/`, or from `YAZI_CONFIG_HOME` when that variable is set.
Write only the options that differ from the defaults; the shipped presets
are at <https://github.com/sxyazi/yazi/tree/shipped/yazi-config/preset>.

In this repository, follow the `chezmoi` skill for source-state rules and
ask the user to apply changes.

Use `prepend_keymap` for bindings that must override defaults and
`append_keymap` for bindings that should only apply when no default matches.
Keep one array style per list.

## Plugins

For standalone Yazi setups, `ya pkg add owner/repo` installs a plugin and
records its revision in `package.toml`; `ya pkg install` restores the recorded
set. Read third-party `main.lua` before installing it.

A local plugin is a `<name>.yazi/` directory containing `main.lua`. Bind it
with `run = "plugin <name>"` in `keymap.toml`, and call
`require("<name>"):setup()` from `init.lua` only when it needs options.

In this repository, plugin and flavor archives are managed as externals in
`docs/externals.org`; do not mix them with `ya pkg`.

Yazi 26.9.1 runs `shell` through `sh -c` without positional arguments, so
`$@` and `$1` are empty. Use Yazi's placeholders instead:

- `%s` for selected files, or the hovered file when nothing is selected;
- `%h` for the hovered file;
- `%d` for selected directories, `%t` for the current tab, `%y` for yanked
  files.

Yazi shell-escapes placeholder values. For a loop over selected files use
`for path in %s; do ...; done`, not `"$@"`.

## Plugin development

### Contexts and state

`cx` is only available in synchronous context and is `nil` in an
asynchronous plugin entry. Choose one of two forms:

- For an entry that needs `cx` throughout, put `--- @sync entry` in the
  leading annotation block at the very top of `main.lua`. Yazi scans only
  initial `---` lines and stops at the first non-`---` line, so an SPDX
  header or any other comment placed above it silently disables the
  annotation and leaves the entry asynchronous. Keep `--- @since` in the
  same top block; previewers use `--- @sync peek` the same way.
- Inside a `--- @sync entry`, run asynchronous APIs and external commands in
  `ya.async(function() ... end)` so the UI does not block. The async closure
  can capture plain values and sendable objects from the sync entry.
- For an asynchronous entry or helper, wrap access to `cx` in
  `ya.sync(function() ... end)`. Return plain strings, numbers, booleans,
  and tables from the sync function. Avoid returning live `File` userdata;
  when a URL is needed, return `tostring(url)` and reconstruct it with
  `Url(...)` in the async context.

- `cx.active.current.hovered` is the hovered file in the current folder.
- `cx.active.selected` is the selected-file collection for the active tab.
- `cx.active.current.cwd` is the current folder URL.

`ya.sync` state is a shared table. Store plugin options there with a small
`set_state`/`get_state` pair instead of relying on globals.

### Files and URLs

`Url` values support `has_root`, `parent`, `name`, `stem`, `ext`, and
`:join()`. Use `tostring(url)` when a command or `fs` API needs a string.

`fs.write(url, data)` writes bytes and truncates an existing file, so there
is no need to remove the destination first. `fs.create("dir_all", url)`
creates parent directories.

To read a file, open it through the VFS and read in chunks:

```lua
local fd, err = fs.access():read(true):open(url)
if not fd then
	return nil, err
end

local chunks = {}
while true do
	local chunk = fd:read(64 * 1024)
	if not chunk or chunk == "" then
		break
	end
	chunks[#chunks + 1] = chunk
end
return table.concat(chunks)
```

Do not call `fd:shutdown()` after a read loop; in Yazi 26.9.1 it can hang the
plugin task. Let the descriptor be collected instead.

### Processes

Use `Command` for external programs. `Command:output()` closes stdin and
collects stdout and stderr. For a child with piped stdin:

```lua
local child = Command("wl-copy"):arg({ "--type", mime }):stdin(Command.PIPED):spawn()
if child then
	local ok = child:write_all(data)
	if ok then
		ok = child:flush()
	end
	if ok then
		local status = child:wait()
		-- use status.success
	end
end
```

`write_all` is buffered. Call `flush()` before `wait()`, otherwise the child
can receive an empty stdin. `wait()` closes stdin and waits for exit.

### Clipboard and MIME

`ya.clipboard()` returns clipboard bytes but does not expose MIME metadata.
On Unix it uses `wl-paste -n` without a type, so it cannot choose between
multiple offered formats.

For MIME-aware operations use:

- `wl-paste --list-types` to enumerate offered types;
- `wl-paste --no-newline --type MIME` to read a specific type;
- `wl-copy --type MIME` to set a type explicitly.

`file:mime()` returns the MIME type Yazi has calculated for a file, or `nil`.
For text files, appending `charset=utf-8` is usually appropriate.

### Plugin entry points

`job.args[1]` is the first positional argument after the plugin name;
`job.args.flag` holds `--flag` options. Dispatch on it to expose multiple
commands from one plugin, for example:

```lua
function M:entry(job)
	if job.args[1] == "copy-file-content" then
		return copy_file_content()
	end
	return save_clipboard_to_file(job)
end
```

Keep `setup()` small: `init.lua` runs synchronously at startup.

## Testing

Unit-test plugin logic with a Lua harness that mocks `ya`, `cx`, `fs`,
`Command`, `Url`, `ui`, and `th`. This catches API and state-machine bugs
without starting the UI.

For integration checks, run Yazi with an isolated configuration and fake
clipboard tools:

- set `YAZI_CONFIG_HOME` to a temporary config directory;
- set `XDG_STATE_HOME` to a temporary state directory and `YAZI_LOG=debug`;
- put fake `wl-copy`/`wl-paste` scripts first in `PATH` and compare their
  output with the expected bytes;
- drive the TUI through a pseudo-terminal (`script` or `expect`) with delays
  between keys. A plain pipe is not enough.

See [references/testing.md](references/testing.md) for a mock harness and an
integration-test recipe.

## Verification

- `stylua --check` and `luac -p` for Lua;
- `tombi format --check` for `keymap.toml`;
- the plugin's test suite, when it has one;
- `git diff --check`.

## Guidelines

- Keep `yazi` and `ya` on the same version.
- Read a third-party plugin's `main.lua` before installing it; plugins run
  with the user's permissions.
- Do not bind destructive commands without a clear `desc`.
- A preview that silently does nothing usually means a missing helper or a
  terminal without image support, not a configuration error.
