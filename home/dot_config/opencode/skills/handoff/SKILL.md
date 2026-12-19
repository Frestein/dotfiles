---
name: Handoff
description: >-
  Use when the user asks for a handoff, wants to pass an unfinished task to
  another session or agent, or wants to resume from a handoff. Triggers include
  "сделай handoff", "передай задачу", "продолжу в другой сессии", "handoff",
  and "продолжи по handoff".
---

# Handoff

Create or resume a compact handoff for the current task. Store persistent
handoff notes on disk under `~/.local/state/opencode/handoffs/` and never
include secrets or sensitive contents.

## Create a handoff

1. Determine the worktree root and a deterministic file path:

   ```sh
   root=$(git rev-parse --show-toplevel)
   slug=$(printf '%s' "$root" | sha256sum | cut -c1-12)
   handoff_dir="$HOME/.local/state/opencode/handoffs"
   install -d -m 700 "$handoff_dir"
   path="$handoff_dir/$slug.md"
   ```

2. Inspect the current state with `git status --short`, `git branch
--show-current`, `git log -1 --oneline`, and `git diff --stat`. Do not
   copy secret values, credentials, private keys, or contents of encrypted or
   otherwise sensitive files; list only paths and summaries.

3. Write the file with these sections:

   ```markdown
   # Handoff: <short task title>

   - Worktree: <absolute root>
   - Branch: <branch or detached HEAD>
   - HEAD: <hash and subject>
   - Status: <clean or summary of dirty files>

   ## Done

   ## In progress

   ## Remaining and next step

   ## Decisions and constraints

   ## Verification
   ```

   In `Done`, include only completed work and the checks that proved it. In
   `Remaining and next step`, make the next action concrete. In `Verification`,
   record checks already run and checks still needed. Include a concise
   `Title:` value suitable for renaming a new session.

4. Report the path and a short summary. Do not paste the whole handoff into
   chat unless the user asks for it.

## Resume from a handoff

1. Locate the file for the current worktree using the same command and hash.
   If it does not exist, list `$HOME/.local/state/opencode/handoffs/*.md`,
   read candidate headers, and pick one whose worktree and branch match; ask
   the user if the match is ambiguous.

2. Verify that the current worktree matches the file's `Worktree` and branch.
   If it belongs to another worktree, tell the user which worktree to open and
   stop without editing files.

3. Run `git status --short` and inspect recent commits to confirm the recorded
   state still matches. Report any drift before continuing.

4. Rename the current session with `tools.opencode.session.rename` when that
   tool is available, using the handoff's short task title.

5. Delete the handoff file with `rm -f -- "$path"` once the state is verified
   and accepted: the resumed session now owns the task. Do not delete it when
   the match was ambiguous, the worktree differs, or verification failed.

6. Summarize what is complete, what remains, and the next step in a few lines.
   Continue from the next unfinished step and do not redo completed work unless
   verification shows it is needed.
