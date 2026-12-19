---
name: Debugging
description: >-
  Use when diagnosing a bug, test failure, crash, unexpected behavior, or
  performance regression, before proposing fixes. Triggers include "разбери
  баг", "не работает", "падает", "debug", "почему не работает", and
  "найди причину".
---

# Debugging

Find the root cause before changing code. Symptom fixes are failure.

## When to use

Use for bugs, failing tests, unexpected behavior, build or config failures,
and performance problems. Apply it especially when a quick fix seems obvious
or when an earlier fix did not work.

## Workflow

1. **Reproduce and read the evidence.**
   - Read the complete error, stack trace, logs, and warnings; note exact
     paths, line numbers, codes, and timestamps.
   - Establish a reliable reproduction or list the missing conditions.
   - Check recent changes: `git status`, `git diff`, `git log`, dependencies,
     configuration, and environment differences.
   - For multi-component failures, gather evidence at each boundary before
     changing behavior; see
     [references/instrumentation.md](references/instrumentation.md).
   - Use project skills for domain tools (`journal`/`journalctl`, `systemd`,
     `dpi-bypass`, etc.) and never disturb active services without approval.

2. **Compare working and broken behavior.**
   - Find similar working code/config or a complete upstream reference.
   - Read it fully, identify relevant differences, and check current upstream
     docs or source instead of relying on memory.
   - Trace where a bad value or state originates; see
     [references/root-cause-tracing.md](references/root-cause-tracing.md).

3. **Test one hypothesis at a time.**
   - State it concretely: "I think X is the root cause because Y."
   - Run the smallest observation or minimal change that can confirm or reject
     it; change one variable at a time.
   - If rejected, record what was learned and form a new hypothesis; do not
     stack fixes.

4. **Fix the root cause and verify.**
   - Keep the change surgical (`less-is-more`); do not add unrelated refactors
     or speculative layers.
   - Reproduce the bug in a failing test or script first when practical
     (`test-writer`).
   - Apply one fix for the root cause, rerun the reproduction and relevant
     checks, and report what ran and what it showed.
   - Add validation only where an observed failure calls for it; see
     [references/defense-in-depth.md](references/defense-in-depth.md).

## Stop rule

After three failed attempts at the same problem, stop and report:

- what was reproduced and verified;
- hypotheses ruled out;
- what is still unknown;
- the remaining options or architectural question.

Do not attempt a fourth fix without user agreement. If the session is long or
context is polluted, offer `handoff`.

## Red flags

Stop and return to evidence gathering when you catch yourself thinking:

- "Just try changing X and see";
- "Probably X, let me fix it" without observing it;
- applying several fixes at once;
- fixing a symptom while the cause is unknown;
- ignoring a failed check or assuming a test passed.
