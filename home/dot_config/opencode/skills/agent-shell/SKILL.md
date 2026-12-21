---
name: agent-shell
description: >-
  Use when working inside Emacs agent-shell, the ACP client for AI agents, when
  the user mentions agent-shell, permission buttons, Agent Question or
  elicitation forms, or when editing the Doom tools/agent module.
---

# agent-shell

Emacs client for agents speaking ACP. The Doom `tools/agent` module configures
it in `home/dot_config/doom/modules/tools/agent/config.el`; OpenCode is the
preferred agent and Mistral Vibe is registered alongside it.

## Asking the user

Agent-shell supports ACP elicitation forms and agent ask/question tools
(OpenCode `question`, Claude `AskUserQuestion`). When a structured question
tool is available, use it instead of plain text: the form renders in the shell
buffer with fields, choices and free-text "Other" controls, and the answer
returns in the tool result during the same turn.

Use the same structured question when offering next steps that need a
decision, such as applying a change or evaluating it in the live Emacs daemon.
Include options for reverting live state when relevant; if no question tool is
available, write the offer as plain text at the end of the answer.

Elicitation is enabled by
`agent-shell-elicitation--experimental-feature-enabled`, a `defvar` set with
`setq`. When it is nil, `elicitation.form` is not advertised during
`initialize`, so agents hide or omit their question tools. Value changes take
effect only for new sessions because the capability is sent in the handshake.

If no question tool is available or a form cannot be raised, write the
question as plain text, end the turn and wait for the next prompt. Offer
numbered options when a choice is needed.

## In-buffer controls

- Permission requests render as buttons in the shell buffer; the user decides
  there. Wait for the selection instead of restating the request as text.
- Elicitation forms render under their tool call as in-buffer controls for the
  user to complete, submit or interrupt; the answer is sent back as the tool
  result. Restored sessions replay an answered questionnaire as prose, not as
  a live form.
- Notifications fire for permission requests, elicitation requests, completed
  turns and failed ACP requests when the session is not visible in a focused
  frame. Clicking one opens the session.
- A prompt submitted while a turn is running is queued; agents advertising
  steering (Claude, Codex) can accept a prompt mid-turn instead.

## Capabilities

- ACP elicitation form responses (single- and multiple-choice, free-text fields,
  option previews); URL-mode elicitation is not advertised.
- Tool-call permission requests and text-file read/write requests from ACP
  agents.
- Session list, resume, fork and system prompts when the agent advertises
  them; image and embedded-context prompt blocks when supported.
- Inline Markdown images in agent messages: image markup with alt text and
  a local path or remote URL is rendered in the buffer.
- Session restore with verbose transcripts, viewport interaction and desktop
  notifications through the Doom module's event subscriptions.
- Experimental ACP extensions such as server-initiated `session/push`; the
  elicitation form renderer is opt-in and skips schema constraint validation.
