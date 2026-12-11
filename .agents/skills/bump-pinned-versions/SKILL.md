---
name: bump-pinned-versions
description: >-
  Use when bumping pinned chezmoi external versions with
  scripts/bump-pinned-versions.py, processing nvchecker results, or when the
  user mentions `versions.toml`, `nvtake`, `.nv_new.json`, version hooks or
  stale external pins. The agent runs only `--dry-run`.
---

# Bump pinned versions

`scripts/bump-pinned-versions.py` compares nvchecker results with
`home/.chezmoidata/versions.toml`, edits the pins, commits and runs `nvtake`.
Human-facing documentation is `docs/bump-pinned-versions.org`.

## Agent workflow

1. Run only `python3 scripts/bump-pinned-versions.py --dry-run`. The script
   refreshes `.nv_new.json` with `nvchecker -c .nvchecker.toml` and reads new
   names with `nvcmp -c .nvchecker.toml -q -n`. Without `--dry-run` it edits
   files, commits and takes versions — leave the real run to the user.
2. Report the `Pending version bumps:` list as `name: old -> new`. No output
   means there is nothing to bump.
3. Explain skipped names instead of adding pins for them: a name absent from
   `versions.toml` has no pin and will not be taken by `nvtake`; a name absent
   from nvchecker results is also skipped. Keys in `versions.toml` must mirror
   nvchecker package names exactly.
4. On a real run the script commits as
   `chore(chezmoi): externals: bump pinned versions` with one
   `- name: old -> new` line per change, then runs `nvtake` for the bumped
   names. If `nvtake` is skipped, nvchecker keeps reporting the same update.
5. Ask the user to run `chezmoi apply -R` afterwards to refresh the externals,
   with a clean working tree before the real run.

## Manual single-pin path

For one pin, edit `home/.chezmoidata/versions.toml`, show the diff and ask the
user to commit, run `nvtake -c .nvchecker.toml <name>` and `chezmoi apply -R`.
Do not invent a new key: the value must match the nvchecker package name.

## Version hooks

`home/.chezmoidata/version_hooks.toml` maps a version key to a command that
runs after apply, for example `deno install` for the pot provider. These are
user-side post-apply steps; the agent does not execute them.

## Iron rules

- Never run the script without `--dry-run`: it commits and takes versions.
- Never read `~/.config/nvchecker/keyfile.toml` (a gopass-backed token), and
  never paste its value into chat or logs.
- Never edit generated `home/.chezmoiexternals/*.toml.tmpl` files directly;
  the external declarations come from `docs/externals.org`.
