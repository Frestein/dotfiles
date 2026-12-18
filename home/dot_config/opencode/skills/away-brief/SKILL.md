---
name: Away brief
description: >-
  Use when the user asks for a concise status summary or report when returning
  to work, or before handing off a long session. Triggers include "away brief",
  "итог", "подытожь", "что сделано", and "отчёт о работе".
---

# Away brief

Produce a short report in the user's language, at most 60 lines, using these
four sections:

- **Done** — only work that is real and verified: committed changes, passing
  checks, files actually written. Never report something as done just because
  the agent claimed it.
- **Stuck** — what is blocked or incomplete, and why.
- **Needs you** — decisions or actions waiting for the user; keep this visible
  even if the Done section is long.
- **Spend** — quota, cost, or usage if the current tools or context expose it;
  otherwise write `unknown`.

Keep bullets short and concrete. Do not speculate about work that was not
performed. If the session is short, still keep the same four headings and
avoid padding.
