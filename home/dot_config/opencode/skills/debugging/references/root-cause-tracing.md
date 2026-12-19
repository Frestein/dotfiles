# Root cause tracing

Trace a bad value or state backward to where it first becomes wrong. Fix the
source, not the place where the symptom appears.

1. Start at the failure point and write down the exact bad value, state, or
   error. Include what you expected instead.
2. Identify which component produced that value or state. Keep one link per
   step: producer, transformation, consumer.
3. At each boundary ask:
   - What entered the component?
   - What left it?
   - Was the input already wrong, or did this component corrupt it?
4. If the input was already wrong, move one step backward and repeat. Stop at
   the first place where correct input becomes incorrect.
5. Check related callers or shared state before fixing: the same bad input may
   come from multiple paths.
6. Fix the origin and verify the original failure. Do not add a guard at a
   downstream layer unless the same failure is still possible there and the
   guard is justified.

For multi-layer systems, record the trace in your working notes, for example:

```text
symptom: request fails with reset
  <- transport layer reports ECONNRESET
  <- provider adapter closes stream after error status
  <- gateway returns 429 with capacity message
  <- request selected a model pool that is temporarily empty
```

If the trace stops because a layer has no observable evidence, add temporary
metadata-only instrumentation at that boundary rather than guessing.
