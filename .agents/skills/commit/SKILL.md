---
name: Commit message
description: 'Use when the user asks to write or create a commit in Russian or English ("напиши коммит", "пиши коммит", "write a commit"), or when preparing changes for a commit in this repository. Conventional Commits (CC) rules live in docs/commit-conventions.org.'
---

# Commit message workflow

## Iron rule

Read `docs/commit-conventions.org` before drafting any commit message. It is
the project-specific source of truth; never rely on memory. Follow the global
`git-workflow` skill for general commit workflow and history rules.

## Project rules

- Use one of the seven types listed in the document.
- A scope is optional. When present, use exactly one canonical scope from the
  `canonical-scopes` block in `docs/tooling.org`; do not combine scopes or
  invent aliases. For a component without a canonical scope, ask the user
  whether to add one and propose concrete names; omit the scope only for
  changes that are not component-specific. When a component with a scope is
  removed, ask the user whether to remove that scope, then remove it from
  `docs/tooling.org` and regenerate `prek.toml` by tangling that file.
- The subsystem prefix is optional in the description, e.g.
  `feat(emacs): lua: add lsp config`. Omit it when the scope already names the
  subsystem.
- Wrap code identifiers in backticks in the subject. Example:

  ```text
  fix(systemd): check-disk-usage: use `OnCalendar` instead of `OnUnitActiveSec`
  ```

- Keep the subject within 50 characters when possible; 72 is the hard limit.
- Separate the subject from the body with a blank line; wrap the body at 72.
- Follow `docs/commit-conventions.org` for message formatting and hooks; the
  `check-commit-body` hook enforces the limits.
- The description is lowercase and has no trailing period.

## Verification

- Confirm protected files were not staged; check them with
  `git ls-files -v | grep '^S'` before committing.
- Check the message width with
  `python3 scripts/check-commit-body.py .git/COMMIT_EDITMSG`.

## History

Follow the global `git-workflow` skill for commit history, amend, `fixup!`,
and rewrite rules. Check publication status with `git status -sb` or
`git log <upstream>..HEAD` before any rewrite.
