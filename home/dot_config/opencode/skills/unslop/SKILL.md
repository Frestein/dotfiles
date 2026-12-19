---
name: Unslop
description: >-
  Use when editing human-facing prose such as documentation, README files,
  commit messages, comments, or reports to remove AI-style filler and make
  the text concrete. Triggers include "unslop", "убери воду", "почисти текст",
  "причеши документацию", and "почисти коммит".
---

# Unslop

Tighten text written for a human reader without changing its meaning or the
author's voice. Apply it to prose, commit messages, and comments; do not
rewrite code, identifiers, command output, or untouched neighboring text.

## Process

1. Read the target text and the surrounding context. Check repository rules
   first, especially `docs/commit-conventions.org` for commits and
   `docs/formatting.org` for formatting.
2. Remove filler and tells: puffery, vague claims, repeated synonyms, empty
   transitions, hedge stacking, decorative formatting, and invented detail.
   See [references/patterns.md](references/patterns.md).
3. Replace vague wording with concrete facts: commands, paths, versions,
   observed behavior, or the actual reason for a change. Do not invent facts
   that were not in the source; ask if the needed detail is missing.
4. Keep the original structure unless it is what makes the text hard to read.
   Shorten sentences, use active voice, and prefer plain words when they are
   clearer. Preserve technical terms that have an exact meaning.
5. Re-read only the changed passage: does every sentence still say something
   useful, and does it sound like the same author? Expand unexplained
   abbreviations or restore nuance if the edit removed meaning.
6. Run the repository formatter/check required for the edited file.

## Boundaries

- Do not add personality, opinions, or rhetorical flourishes just to make
  neutral technical documentation "sound human".
- Do not edit prose outside the requested scope or silently change facts,
  claims, links, requirements, or code examples.
- For commit messages, keep the Conventional Commit subject and body limits
  from `docs/commit-conventions.org`; for docs, keep links and examples
  working.
