# Instrumentation and boundary evidence

When a system has several layers, determine which layer fails before changing
behavior. Treat every layer as a boundary with observable inputs and outputs.

## Collect evidence

1. List the boundaries in the path, for example: client -> ACP server ->
   OpenCode session -> provider HTTP client -> network -> provider.
2. At each boundary, record what is needed to distinguish healthy from broken
   behavior: status, error type, timing, request/response shape, configuration
   source, or whether a process is running.
3. Prefer existing logs, status commands, local mock servers, and read-only
   probes first. Add temporary debug output only at the boundaries that remain
   unclear.
4. Run one reproduction with instrumentation and compare observations across
   layers. Find the first boundary where expected output becomes wrong.

## Safety and hygiene

- Log metadata only: error type, status, attempt, timing, selected option,
  and redacted identifiers. Never log tokens, credentials, private keys,
  prompt contents, or sensitive file contents.
- Use the scratch rules from `AGENTS.md` for temporary logs and remove them
  when the investigation is finished.
- Do not stop, restart, or reconfigure active network, display, or Emacs
  services while diagnosing from inside an agent session. Ask the user or use
  an isolated test where possible.
- Remove temporary instrumentation once the cause is identified unless it is
  useful ongoing diagnostics with acceptable noise and no sensitive data.

## Avoid arbitrary waits

Do not use bare `sleep` as proof that a service is ready. Wait for a concrete
condition (port open, process alive, file written, response code, log marker)
with a bounded timeout, then report whether the condition was met or timed
out.
