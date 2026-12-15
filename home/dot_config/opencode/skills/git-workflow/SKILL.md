---
name: Git workflow
description: >-
  Use when committing changes, preparing commits, or deciding between a new
  commit, amend, fixup, squash, or history rewrite in any repository.
---

# Git workflow

## Before committing

- Resolve the repository root with `git rev-parse --show-toplevel` and read
  the repository's commit conventions before drafting a message; never rely
  on memory or another repository's conventions.
- Run `git status` and `git diff` to inspect the changes.
- When the user says "write a commit", "напиши коммит", or "пиши коммит",
  create the commit, not only draft its message. Show only the message when
  the user asks for the message alone or when the changes are not ready to
  commit.
- Stage only the files intended for the commit; leave unrelated modifications
  unstaged.
- Put explicit line breaks in the commit body with multiple `-m` arguments or
  `git commit -F <file>`.
- After committing, verify with `git show --stat --oneline HEAD`.

## Commits

- Commit logical changes as work progresses; split unrelated changes into
  separate commits.
- Keep one logical change per commit. When a follow-up edit belongs to an
  existing unpushed commit, do not choose silently between creating a new
  commit, amending it, or adding a `fixup!` commit.
- Ask the user before amending an existing commit or creating a `fixup!`
  commit. Name the target commit and the proposed method: `amend`, or
  `fixup!` followed by `--autosquash`. Wait for explicit confirmation.
- Do not amend, create `fixup!`, or run `rebase --autosquash` without that
  confirmation.

## History

- Never rewrite published history without explicit user approval.
- Check publication status immediately before rewriting with `git status -sb`
  or `git log <upstream>..HEAD`.
- Before squashing or rebasing, confirm the exact commit list or range with
  the user.
- Never force-push without a separate explicit request.
