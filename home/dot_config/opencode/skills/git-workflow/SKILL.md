---
name: Git workflow
description: >-
  Use when committing changes, preparing commits, or deciding between a new
  commit, amend, fixup, squash, or history rewrite in any repository.
---

# Git workflow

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
