# Communication

- Talk to the user in Russian.
- Write code, comments, documentation, commit messages and other repository
  files in English unless the user explicitly asks for Russian.
- If the current client does not provide the ask/question tool (for example
  agent-shell in Emacs), ask in plain text at the end of the answer without
  repeating the answer, then end the turn and wait for the user's next prompt.

# External actions

- Never run `gh issue create`, `gh pr create`, or any other command that
  publishes content or changes remote state without explicit user approval.
  Show the target, title, and full content first. A request to "report a bug"
  authorizes drafting only, not publishing.

# GitHub

- Use `gh-public` for GitHub commands that stay within public repositories:
  it runs `gh` with a public-only token. Writes go through `gh-public --write`
  and require approval.
- Use plain `gh` only when a private repository or the main account is
  explicitly involved; the policy asks for confirmation.

# Skills

- Always load the `chezmoi` skill before reading or editing any dotfile in
  the chezmoi repository.
- Always load the `commit` skill before drafting a commit message.
- Always load the `skill-authoring` skill when creating or editing a skill in
  `home/dot_config/opencode/skills/`, `.agents/skills/` or `docs/externals.org`.
- Prefer unified cross-agent conventions: keep project skills in
  `.agents/skills` and project instructions in `AGENTS.md` instead of
  tool-specific copies (`.opencode/skills`, `.claude/skills`). The global
  config stays in `~/.config/opencode` so skills and settings persist across
  projects.
- Skills may mention deployed paths such as `~/.config/...` or `~/.ssh/...`.
  Translate those writes into the chezmoi source state; never edit deployed
  targets or read local configs excluded by `.chezmoiignore`.

# Formatting

- Never align tables by hand. After editing a file, run the formatter from
  `docs/formatting.org` on every changed file before reporting the work done:
  `prettier --write` for Markdown/YAML/JSON, `org-table-align` for Org tables,
  `stylua` for Lua, `shfmt` for shell, `ruff format` for Python.
- Verify with `prettier --check` (or the equivalent formatter check) and
  `git diff --check` before finishing.
