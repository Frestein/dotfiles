---
name: Git workflow
description: >-
  Use when committing changes, preparing commits, or deciding between a new
  commit, amend, fixup, squash, or history rewrite, or when managing git
  worktrees in any repository.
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

## Worktrees

- Use a separate git worktree and branch for each agent session or task that
  modifies files: one worktree, one branch, one session. Never let two agents
  share a worktree.
- Keep the main worktree clean for integration. Integrate a session branch
  only after review, usually by merging or cherry-picking it into main.
- Create worktrees only in directories allowed by the environment's external
  path policy and move the session working directory into the worktree.
- Run isolated tests, linters, static checks, and builds inside the worktree.
  Operations that need deployed or shared state are coordinated with the user
  instead of being run from the worktree.
- Do not apply dotfile or system deployments from a worktree; merge first or
  ask the user to preview the worktree with the project's own mechanism.
- Do not copy local index metadata such as `skip-worktree` flags into new
  worktrees unless the project requires it. Never edit or stage protected
  state files in any worktree.
- After merging a worktree branch into main, verify that the branch is fully
  merged and the worktree is clean, then remove the worktree and delete the
  merged branch. Do not remove unmerged, dirty, or other sessions' worktrees
  and branches; leave them in place and report.

## History

- Never rewrite published history without explicit user approval.
- Check publication status immediately before rewriting with `git status -sb`
  or `git log <upstream>..HEAD`.
- Before squashing or rebasing, confirm the exact commit list or range with
  the user.
- Never force-push without a separate explicit request.
