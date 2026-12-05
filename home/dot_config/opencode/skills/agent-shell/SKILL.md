---
name: agent-shell
description: >-
  Use when working inside Emacs agent-shell, the ACP client for AI agents, or
  when the user mentions agent-shell, permission buttons or elicitation forms.
---

# agent-shell

Emacs ACP client for AI agents.

## Asking the user

The client does not support the agent's ask/question tool. Write the question
as plain text, end the turn and wait for the user's next prompt. Offer numbered
options when a choice is needed.

Permission requests and ACP elicitation forms are rendered in the shell buffer
as buttons and form controls; act on them there instead of restating them as
text.
