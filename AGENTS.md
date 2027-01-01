# Repository instructions

## Before editing

- Chezmoi conventions are documented in
  `home/dot_config/opencode/skills/chezmoi/references/chezmoi-conventions.md`;
  read them before working with dotfiles.
- Commit conventions live in `docs/commit-conventions.org`; read them before
  drafting a commit message.
- Formatting conventions are documented in `docs/formatting.org`; read them
  before editing repository files.
- Do not document command keybindings; they are user-specific.
- Load the `journal` skill before running `journalctl`; user-unit logs live in
  the system journal and use `--user-unit=<name>.service`, not `--user -u`.

## Git worktrees

Before modifying any file in the repository, use a separate git worktree and
branch for the session: one worktree, one branch, one session. Create it with
`worktree_create` in a directory allowed by the OpenCode external path policy
and move the session working directory into it before editing, testing or
tangling. Never edit the main worktree directly; keep it clean for
integration.

- Never deploy from a worktree; deploying source state is the user's
  responsibility from the main worktree.
- To test a worktree branch, the user can apply only the affected targets with
  `chezmoi --source <worktree> apply <target>` and return to the main source
  with `chezmoi apply <target>`. The `~/.local/bin/chezmoi` shim enforces this
  for linked worktrees: it refuses full applies and scope-expanding flags,
  protected targets (including directories covering them), branches that do
  not contain main HEAD, and main sources with local changes to affected
  paths.
- Isolated tests, linters, tangling, and byte compilation can run inside the
  worktree without applying the source state.
- Linked worktrees must not contain locally protected state files. Run
  `python3 scripts/worktree-protect.py` from a linked worktree before editing;
  it marks protected paths from the main index as `skip-worktree` and removes
  their source copies. Never recreate, edit, apply or stage protected targets
  from a linked worktree. The watcher updates only the main source state (see
  [Locally protected state files](#locally-protected-state-files)).
- Run `python3 scripts/worktree-links.py` in each main or linked checkout to
  create ignored hidden target-name symlinks next to encoded config files
  (for example `dot_luarc.json` -> `.luarc.json`); rerun it after adding or
  removing encoded config files. Only hidden target aliases are generated:
  chezmoi ignores dotfiles in the source tree, while non-hidden aliases would
  conflict with their source entries. These symlinks are derived artifacts and
  must not be committed.

### Integrating session branches

Integrate session branches without merge commits or their default
`Merge branch ...` messages. Keep main linear:

1. Before integrating, rebase the session branch onto current `main` from its
   worktree (`git rebase main`) and rerun the relevant checks.
2. From main, integrate with `git merge --ff-only <branch>`. Never use a plain
   `git merge`, `--no-ff` or a hand-written merge commit. If `--ff-only` fails,
   rebase the session branch onto main first and retry.
3. Do not overwrite, stash or commit unrelated uncommitted main changes. If
   they block the fast-forward, report the conflict and ask the user.
4. After a fast-forward, verify linear history and remove the merged worktree
   and branch.

## Git signing

Every commit must carry a valid GPG signature.

- Never disable signing for repository commits: no `--no-gpg-sign`, no
  `-c commit.gpgsign=false`, and no null `GIT_CONFIG_GLOBAL` /
  `GIT_CONFIG_NOSYSTEM` around real commits.
- Never create commits through plumbing such as `git commit-tree`, squash
  scripts, or history rewrites without `-S`; with `git filter-branch` use
  `--commit-filter 'git commit-tree -S "$@"'`.
- After every commit, amend, rebase, or filter-branch verify that
  `git log --format=%G?` reports `G` for every new commit and that author and
  committer are `Frestein <fresteinart@gmail.com>`.
- These hooks enforce the policy: `check-commit-signing` checks the signing
  configuration before committing, and `check-commit-signatures` rejects
  unsigned commits before pushing. Do not bypass them.
- If signing fails, stop and report the failure instead of creating an
  unsigned commit.

## Chezmoi source state

All changes are made in the source state only, never in deployed targets
under `$HOME`. Applying the source state is the user's responsibility.
Never edit a target directly. The one exception is `~/.vibe/config.toml`,
see [Vibe config](#vibe-config). Removing an obsolete deployed target that
has no source counterpart is allowed only after explicit user approval
obtained through the client's `question` tool when available (otherwise
plain text); remove only the exact approved target path.

Never run `chezmoi apply`, `chezmoi status`, `chezmoi diff`, `chezmoi init`,
`chezmoi update`, `chezmoi add --encrypt`, `chezmoi re-add` (including
`--re-encrypt`), or `chezmoi execute-template`. `execute-template` can render
secret-backed templates; `re-add` copies deployed files back into the source
state and can involve encrypted files.

## Chezmoi data and templates

- Contents of `.chezmoidata/*.yaml` and `.toml` are merged into the root
  template data, not nested under a key derived from the filename. Wrap
  values in a top-level key (for example `fzf:`) to namespace them.
- Avoid hard-coded absolute home paths in source files. Use `~` or `$HOME`
  when the target format expands them; otherwise convert the file to `.tmpl`
  and use `{{ .chezmoi.homeDir }}` so the configuration does not depend on the
  username.
- Templates must be human-readable: use block form with trim markers
  (`{{- range ... }}` / `{{- end }}`), not an action and a value on one line.

## File naming

State the file format explicitly in the name: `config.sh`, `notes.md`,
`settings.toml`. Exceptions:

- Executables invoked by bare name via `PATH`, e.g.
  `~/.local/bin/sessionctl` or `~/.local/bin/jamesdspctl`: no extension, the
  shebang selects the interpreter.
- Internal helpers in `~/.local/libexec` are program entry points invoked
  by absolute path and are not added to `PATH`; like `PATH` commands, they
  have no extension and use a shebang. Configuration-specific helpers stay
  next to their configuration, such as `~/.config/hypr/scripts/`.
- Conventional Unix dotfiles and config names: `.profile`, `.bashrc`,
  `config`, `zathurarc`, `npmrc`, `pythonrc`, `tridactylrc`, `env`, `README`,
  `LICENSE`, and similar.

## Generated files

Tangled outputs are marked `linguist-generated` in `.gitattributes`, and their
Org sources are marked `linguist-detectable`. When adding a literate source,
add both attributes so forges track the Org file instead of the output.

## Project-specific notes

- Hyprland config details are in `docs/software.org`.
- DNS, routing and DPI bypass configuration is documented in
  `docs/software.org`.

## Sensitive files and access boundaries

- Reading, editing, globbing, and grepping files outside the active
  repository/worktree root is allowed only where the OpenCode
  `external_directory` policy explicitly allows it. The active repository root
  is the root of the worktree the current session works in. Do not bypass policy
  restrictions through shell commands or indirect reads.
- Never read deployed files marked as sensitive by the chezmoi conventions
  (encrypted-source results, gopass-rendered configs, credentials, browser
  profiles, token stores, anything excluded by `.chezmoiignore`) — read the
  source copy instead.
- The agent's own skills under `~/.config/opencode/skills/` may be read when
  auditing skill style or resolving a skill ID.
- Never invoke secret backends (`gopass`, `secret-tool`, `pass`), read shell
  histories or the zoxide database (`zoxide query`, `zoxide edit`, and the
  `z`/`zi` aliases), or print private key material. Those shell commands are
  denied by the `policies` block in
  `home/dot_config/opencode/opencode.jsonc.tmpl`; this rule explains why.
- Never read mpv viewing history or watch-later state: `watch_history.jsonl`,
  files under the mpv watch-later directory, or any other local file containing
  the list of played files. Ask the user for metadata (file size, line count)
  instead of opening these files.

## Special files

### Locally protected state files

The following sources are updated by `chezmoi-watcher.service` and marked
locally with `git update-index --skip-worktree`, so they do not appear in
`git status` and are not picked up by `git add -A`:

- `home/dot_config/doom/encrypted_bookmarks.eld.asc`
- `home/dot_config/private_YouTube Music/encrypted_config.json.asc`
- `home/dot_config/private_goofcord/GoofCord/encrypted_settings.json.asc`
- `home/dot_config/private_qalculate/qalc.cfg`
- `home/dot_config/rclone/encrypted_private_rclone.conf.asc`

Never stage or commit these files unless the user explicitly asks to record
significant changes. Before committing, check the protected files with
`git ls-files -v | grep '^S'`.

To commit a change:

```sh
git update-index --no-skip-worktree <path>
git add <path>
git commit -m '...'
git update-index --skip-worktree <path>
```

The flags live only in the local `.git/index`. After cloning or recreating
`.git`, re-apply them:

```sh
git update-index --skip-worktree -- \
  home/dot_config/doom/encrypted_bookmarks.eld.asc \
  "home/dot_config/private_YouTube Music/encrypted_config.json.asc" \
  home/dot_config/private_goofcord/GoofCord/encrypted_settings.json.asc \
  home/dot_config/private_qalculate/qalc.cfg \
  home/dot_config/rclone/encrypted_private_rclone.conf.asc
```

### Vibe config

`~/.vibe/config.toml` is machine-managed by the Vibe CLI: every saved
setting rewrites the whole file, so comments and formatting are not
preserved there and must not be expected. Edit this deployed target
directly and treat it as machine output. `chezmoi-watcher.service` picks
the file up and re-adds it into the source state, so do not hand-edit the
source copy under `home/private_dot_vibe/` — the re-added result replaces
it.

Knowledge carried over from the comments of the old templated source:

- Permission rules mirror the policies in
  `home/dot_config/opencode/opencode.jsonc.tmpl`; the bash denylist in
  turn mirrors the prohibitions in this file (chezmoi commands, secret
  backends, clipboard and zoxide history).
- `outside_workdir = "deny"` closes everything outside the working
  directory; allowlist grants are checked before this boundary, and the
  scratchpad stays exempt.
- Shell allowlist/denylist entries match each compound-command part by
  prefix: `command == pattern` or `command.startswith(pattern + " ")`.
- File tools match entries with fnmatch over the absolute path; the
  denylist is checked before the allowlist, so sensitive targets inside
  the granted directories stay protected.
- `sensitive_file_patterns` replaces the default (the `.env` family), so
  keep those entries when adding secret files reachable through the
  allowlisted directories; matches always ask, even on allowlisted paths.
- `skill_paths` points at `~/.config/opencode/skills` to read the
  OpenCode skills (including external catalogs) directly, no duplicates.
- Telemetry and the Mistral experiments service are off; the experiments
  service also drives the in-app experience surveys.

### Deprecated package data

`.chezmoidata/packages.yaml`, the Arch install script that consumes it
(`.chezmoiscripts/linux/arch/run_onchange_01-install-arch-packages.sh.tmpl`)
and the `get-packages-list` helper are a deprecated proof of concept. They are
not the source of truth for installed packages and are not used in practice.
Never modify any of them, even to remove an entry for software that is being
deleted. The package workflow needs to be rewritten.
