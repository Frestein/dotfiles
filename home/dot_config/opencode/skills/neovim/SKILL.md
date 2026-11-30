---
name: neovim
description: >-
  Use when editing this repository's Neovim config, adding plugins, migrating
  from LazyVim/lazy.nvim to vim.pack, wiring language servers with
  vim.lsp.config and vim.lsp.enable, setting up format-on-save or Treesitter,
  and running nvim headless for scripted edits.
---

# Neovim

The config lives in `home/dot_config/nvim/` and deploys to `~/.config/nvim/`.
Follow the `chezmoi` skill for source-state rules and ask the user to apply
changes. The current setup is LazyVim with lazy.nvim and needs Neovim 0.11+;
a future move to the built-in `vim.pack` needs 0.12+. Check `nvim --version`
before writing config.

## Layout and safe experiments

- `init.lua` bootstraps lazy.nvim and the local modules; plugin specs and Lua
  modules live under `lua/`.
- `lazy-lock.json` pins the current plugins. A future `vim.pack` setup uses
  `nvim-pack-lock.json` instead: commit whichever lockfile is active.
- Use `NVIM_APPNAME` to try changes without touching the live config. The
  repository README shows `NVIM_APPNAME=Frestein/dotfiles/dot_config/nvim nvim`.
- `--clean` starts with no user config: the fastest way to separate a config
  bug from a Neovim bug.
- Back up a config before a large migration, or work under `NVIM_APPNAME`.

## Plugin managers: pick one

**Current — LazyVim / lazy.nvim.** Add plugin specs in the existing `lua/`
layout and let lazy.nvim write `lazy-lock.json`. Inspect the config first:
LazyVim may already provide the plugin or LSP extra you are about to add.

**Planned — `vim.pack` (0.12+).** The built-in manager clones plugins with git
and writes `nvim-pack-lock.json`:

```lua
vim.pack.add({
  'https://github.com/neovim/nvim-lspconfig',
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter', version = 'main' },
})
```

- `vim.pack.update()` opens a review buffer: `:write` applies, `:quit`
  discards. `vim.pack.update(nil, { force = true })` skips review,
  `vim.pack.update(nil, { target = 'lockfile' })` restores locked revisions.
- Remove a plugin by deleting it from `add()` and restarting, then
  `vim.pack.del({ 'plugin-name' })`; use `{ force = true }` only if it is still
  loaded.
- Build steps belong in a `PackChanged` autocommand declared before
  `vim.pack.add()`.
- Never run lazy.nvim and `vim.pack` for the same plugin. Migrate one plugin at
  a time and keep the matching lockfile in git. Plugins are third-party code:
  pin to tags where the project publishes them and review updates before
  applying.

## Language servers

Neovim is the client; servers are separate programs on `PATH`. nvim-lspconfig
ships configs in its `lsp/` directory, so after installing it activation is
one line per server:

```lua
vim.lsp.enable({ 'pyright', 'ruff', 'ts_ls', 'lua_ls' })
```

Customise settings with `vim.lsp.config()`, which merges over plugin defaults:

```lua
vim.lsp.config('lua_ls', {
  settings = { Lua = { runtime = { version = 'LuaJIT' } } },
})
vim.lsp.config('pyright', { root_markers = { 'pyproject.toml', '.git' } })
```

- `'*'` has the lowest priority: plugin `lsp/<server>.lua` files override it.
  Set root markers per server or in `after/lsp/<server>.lua`.
- Replace the deprecated `require('lspconfig').<server>.setup{}` pattern with
  `vim.lsp.config()` for settings and `vim.lsp.enable()` for activation; move
  `on_attach` logic into an `LspAttach` autocommand.
- Built-in maps after attach: `K` hover, `grn` rename, `grr` references,
  `gri` implementation, `gra` code action, `gO` symbols, `CTRL-S` signature
  help. `:lsp restart` and `:lsp stop` manage clients.
- Check resolution with `:checkhealth vim.lsp`; servers marked
  `workspace_required` do not attach without a root marker.

## Format on save and completion

Some servers register formatting only after they attach, so check capability
when saving instead of inside `LspAttach`:

```lua
vim.api.nvim_create_autocmd('BufWritePre', {
  group = vim.api.nvim_create_augroup('my.format', {}),
  callback = function(ev)
    if #vim.lsp.get_clients({ bufnr = ev.buf, method = 'textDocument/formatting' }) > 0 then
      vim.lsp.buf.format({ bufnr = ev.buf, timeout_ms = 2000 })
    end
  end,
})

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('my.lsp', {}),
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    if client:supports_method('textDocument/completion') then
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
  end,
})
```

With several formatters attached, pass `name = 'ruff'` or a `filter` function.

## Treesitter

Neovim bundles parsers for C, Lua, Markdown, Vimscript, Vimdoc and queries;
other languages need parsers from nvim-treesitter (`main` branch wants 0.12,
`tree-sitter-cli` and a C compiler):

```lua
require('nvim-treesitter').install({ 'python', 'typescript', 'tsx' })

vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'python', 'typescript', 'typescriptreact', 'lua' },
  callback = function(ev)
    if pcall(vim.treesitter.start, ev.buf) then
      vim.wo[0][0].foldexpr = 'v:lua.vim.treesitter.foldexpr()'
      vim.wo[0][0].foldmethod = 'expr'
    end
  end,
})
```

`pcall` avoids errors when `install()` has not finished yet. To preinstall on
a new machine:

```sh
nvim --headless -c "lua require('nvim-treesitter').install({ 'python' }):wait(300000)" -c qa
```

Run `:TSUpdate` after updating nvim-treesitter so parsers match the plugin.

## Headless and scripted use

```sh
nvim --headless +qa                                  # load config, exit
nvim --headless "+checkhealth vim.lsp" "+write! lsp-health.txt" +qa
nvim --headless -c 'lua vim.pack.update(nil, { force = true })' -c qa
nvim -l scripts/report.lua src/app.lua               # run a Lua script, then exit
```

- `nvim -l` skips the user config, exposes arguments as `arg[1]...`, and sends
  `print()` to stderr; use `io.write()` for stdout.
- `nvim --headless +qa` exits 0 even if `init.lua` fails. For a failing exit
  code: `nvim --headless -c 'if v:errmsg != "" | cquit 1 | endif' -c qa`.
- Headless regex edits are text replacements, not refactors: check the diff.

## Guidelines

- Keep user overrides in `vim.lsp.config()` or `after/lsp/`, not in plugin
  directories that updates overwrite.
- Language servers are installed outside Neovim; confirm the binary is on
  `PATH` for the process that starts it.
- Do not delete the data directory to fix plugins; use `vim.pack.del()` or the
  lockfile rollback above.
- This skill is derived from TerminalSkills/neovim (Apache-2.0), adapted for
  the LazyVim config here and the planned `vim.pack` migration.
