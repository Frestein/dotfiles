# Defense in depth after root cause

Add defensive checks only after the root cause is understood and fixed. Each
new check must correspond to an observed failure mode or a concrete boundary
where untrusted or unreliable data enters.

- Validate at the boundary where bad input crosses into the system, not only
  deep inside where the symptom surfaced.
- Keep validation close to the invariant it protects; avoid scattering
  duplicate checks everywhere.
- Prefer an explicit error or safe fallback over silently swallowing a
  failure. Include enough context to debug it without leaking secrets.
- Do not add speculative guards, retries, or compatibility layers for failures
  that have not happened and are not expected from the protocol or environment.
- Test the failure path as well as the happy path; a guard that never triggers
  in tests is not proven.
- Verify the original bug is fixed and unrelated behavior is unchanged before
  calling the investigation complete.
