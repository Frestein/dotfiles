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

- Keep one logical change per commit; split unrelated changes into separate
  commits.
- When a follow-up belongs to an existing unpushed commit, choose between a
  new commit, amend, or a `fixup!` commit explicitly with the user.
- Ask before amending or creating a `fixup!` commit: name the target commit
  and method (`amend`, or `fixup!` + `--autosquash`), and wait for
  confirmation.

## Worktrees

- Use a separate git worktree and branch for each agent session or task that
  modifies files: one worktree, one branch, one session. Never let two agents
  share a worktree.
- Keep the main worktree clean for integration. Integrate a session branch
  only after review, using the repository's integration flow.
  Never use a plain `git merge`, `--no-ff` or a hand-written merge commit.
  If `--ff-only` fails, rebase the session branch onto main first and retry.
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

## Signing

- Every commit must be signed with a valid GPG signature.
- Never use `--no-gpg-sign`, `-c commit.gpgsign=false`, or a null
  `GIT_CONFIG_GLOBAL` / `GIT_CONFIG_NOSYSTEM` for repository commits.
- Never create commits through plumbing such as `git commit-tree`, squash
  scripts, or history rewrites without `-S`. With `git filter-branch`, use
  `--commit-filter 'git commit-tree -S "$@"'`.
- After every commit, amend, rebase, or filter-branch, verify with
  `git log --format=%G?` that every new commit reports `G`, and check that
  author and committer match the configured identity.
- If signing fails, stop and report it instead of creating an unsigned
  commit.
- Do not bypass `pre-commit` signing checks or `pre-push` signature checks.

## History

- Never rewrite published history without explicit user approval.
- Check publication status immediately before rewriting with `git status -sb`
  or `git log <upstream>..HEAD`.
- Before squashing or rebasing, confirm the exact commit list or range with
  the user.
- Never force-push without a separate explicit request.
