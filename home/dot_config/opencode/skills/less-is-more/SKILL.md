---
name: Less is more
description: >-
  Use when implementing a change, simplifying code, or reviewing a diff for
  unnecessary complexity. Triggers include "less is more", "упрости",
  "слишком сложно", "что можно удалить", and "simplify this change".
---

# Less is more

Keep the smallest change that solves the actual problem.

1. Before writing code, check whether the change is needed at all, whether the
   repository already has a helper for it, and whether the standard library,
   platform, or an installed dependency already provides it.
2. Do not add speculative abstractions, configuration knobs, compatibility
   shims, or "for later" scaffolding. Handle only failures that can actually
   happen.
3. Match the existing project patterns and follow repository instructions;
   touch only lines required by the request.
4. After implementing, review the final diff as if reviewing someone else's
   change. Cut code, options, and noise that do not directly serve the task,
   then run the relevant checks.
5. Report what was simplified or removed, not just what was added.
