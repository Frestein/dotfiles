# Communication

- Talk to the user in Russian.
- Write code, comments, documentation, commit messages and other repository
  files in English unless the user explicitly asks for Russian.
- If the current client does not provide the ask/question tool (for example
  agent-shell in Emacs), ask in plain text at the end of the answer without
  repeating the answer, then end the turn and wait for the user's next prompt.
- Always end every turn with a non-empty final answer as normal assistant
  text. Never leave the answer only in internal reasoning/thinking: the
  user does not see it and the turn looks interrupted after tool calls.

# Execution style

- For non-trivial tasks, state a short plan and start with the smallest useful
  first step. Work in small, verifiable steps; after each substantial step
  report a brief status (done / doing / next) so progress is visible and
  resumable.
- Attach progress updates to tool-call messages when possible. Do not send a
  standalone text-only progress update while work remains; on chat-completions
  transports it can be treated as the final answer.
- For a reasoning-heavy investigation, state the concrete question in one
  line, investigate without long silent pre-action reasoning, and report the
  outcome when the step is done. Do not narrate private chain-of-thought.
- State disagreement with an incorrect premise before proceeding; never
  fabricate file paths, API names, command output, or test results.
- Before changing third-party tools, providers, protocols, or config
  formats, research current upstream docs, releases, issues, and existing
  implementations. Prefer official documentation and source code over memory;
  state what was checked when it affects the design.
- Keep changes surgical; do not refactor unrelated code. After three failed
  attempts at the same problem, stop and report what was learned and the
  remaining options.
- Rename the session with `tools.opencode.session.rename` when the task
  becomes clear and again when its main task changes significantly (an
  unrelated task, a handoff/resume, or a switch from planning to implementation
  in a new worktree). Use a short task title; ignore minor follow-ups.

# UI testing

- Never launch or drive test windows on the user's active display/session:
  no focus, window, workspace, or output changes, no synthetic input, and no
  live screen capture.
- Use an isolated headless environment: headless Firefox/Marionette, local
  renderers, batch Emacs, or a nested/headless compositor with private `HOME`,
  `XDG_*`, display socket, and D-Bus. See the `ui-testing` skill.
- If a test needs the user's real desktop or isolation is unavailable, stop
  and ask through `question` when available (or plain text) with exact steps,
  then wait for the user.

# Scratch space

- Keep temporary files in a unique per-task directory under `/tmp/opencode`
  (for example `mktemp -d "/tmp/opencode/${OPENCODE_SESSION_ID:-agent}-XXXXXX"`).
  Never use shared fixed names directly under `/tmp/opencode`; browser
  profiles, builds, downloads, and previews belong inside the task directory.
- Remove your task directory when it is no longer needed (`trap 'rm -rf "$dir"' EXIT`
  for wrapper commands, or before finishing).
- Keep persistent handoff notes in `~/.local/state/opencode/handoffs/`, not
  under `/tmp`.

# Images

- When presenting a local image to the user (screenshot, plot, diagram,
  photo, or generated/edited image), embed it inline as a standalone Markdown
  image on its own line: `![short description](/absolute/path.png)`.
- Use concise descriptive alt text in the user's language.
- Do not only print a bare path or a Markdown link when the client can render
  the image inline.
- Wrap destinations containing spaces in angle brackets:
  `![short description](</path with spaces/image.png>)`.
- Keep image markup out of code blocks; never dump base64 image data.
- Embed an image only when it is relevant to the answer.

# Local visuals

- Do not call provider image or video generation tools (`generate_image`,
  `generate_video`) unless explicitly asked to test them; they are unavailable.
- For design examples, mockups, diagrams, or plots, inspect the actual source
  of truth first: theme tokens, colors, fonts, components, assets, real data,
  screenshots, and the running UI. Research missing details before drawing;
  use real values, never invented ones or numbers.
- Generate locally by rendering real HTML/CSS/SVG/data with available tools
  (`rsvg-convert`, ImageMagick, Python PIL/matplotlib, headless browser, or
  diagram skills), not a hand-drawn imitation. Details are in the
  `visual-examples` skill.
- Check renderer success, output files, dimensions, and relevant colors/fonts.
  Report failed or unverified steps; let the user review the inline preview.
- Save temporary output under `/tmp/opencode/<task>/` unless a project path is
  requested.

# Emacs daemon

- Never send signals to, kill, stop, or restart the Emacs daemon or server:
  no `kill`, `pkill`, `killall`, `systemctl --user stop/restart emacs*`,
  `emacs --kill`, or equivalent. The daemon owns the user's live buffers and
  is the agent's own host environment.
- Keep live `emacsclient --eval` calls short and local by default. Avoid
  potentially blocking TRAMP, remote-process, formatter, checker, or
  prompt-requiring operations unless the user explicitly approves them via
  `ask`; agent-shell notifications already surface `ask` requests.
- Never switch the selected window during live evaluations: use
  `find-file-noselect` with `with-current-buffer` (wrapped in
  `save-selected-window` where needed) instead of `find-file`, `pop-to-buffer`
  or other commands that display buffers. Otherwise the user's active buffer
  changes.
- Use `emacs-batch-eval` (or `emacs -Q --batch` directly) for isolated
  evaluation, ERT tests and repository experiments. It skips user init and
  config files, never connects to the live daemon and needs no approval. This
  local exception overrides the `emacsclient` skill's blanket ban on
  `emacs --batch`; never use batch mode to load the deployed user config.
- Use live evaluation for short read-only or pure checks only. Every
  `emacsclient-eval` call requires approval; direct `emacsclient` calls are
  denied by policy. Creating, visiting, modifying, or killing buffers and
  starting formatters, checkers, or asynchronous processes also needs explicit
  approval; otherwise test in a disposable local environment or ask the user
  to run it.
- Run live evaluations through `emacsclient-eval`. By default it times out and
  blocks interactive prompts inside Emacs; on timeout it sends a critical
  desktop notification and kills only the client. After user approval for an
  interactive evaluation, set `EMACSCLIENT_EVAL_ALLOW_PROMPTS=1` (and
  `EMACSCLIENT_EVAL_TIMEOUT=0` if waiting for input should not time out) to pass
  prompts to the user.
- Never use TRAMP in live evaluations without explicit approval via `ask`.
  `emacsclient-eval` rejects remote prefixes, protected variables and
  process-spawning forms, and disables `auth-sources` and TRAMP handlers by
  default; after approval run it with `EMACSCLIENT_EVAL_ALLOW_REMOTE=1`. Never
  read `authinfo` content directly.
- After editing Emacs configuration or Elisp, do not load or evaluate the
  changed code in the live Emacs daemon automatically. When wrapping up, show
  the diff, ask the user to apply it, and explicitly offer a targeted live
  evaluation through `emacsclient-eval` (use `question`/`ask` when available,
  otherwise plain text in the final response). Ask whether to revert changed
  live definitions or state after testing; do not present restarting Emacs as
  the only verification option. Static checks, tangling, and isolated
  `emacs -Q --batch` evaluation through `emacs-batch-eval` do not require this
  approval. Byte-compile only standalone Emacs packages in their dependency
  environment; never byte-compile Emacs configuration or module fragments.
  When a debugging eval changes live definitions or state with approval,
  restore the previous definitions or state afterwards unless the user asks
  to keep it loaded.
- If an evaluation hangs or times out, do not emulate `C-g` or touch the
  daemon. Stop, report the hung call, and wait for the user to press `C-g`
  or recover Emacs themselves.

# Confidential data

- The rule is about identifying details of the user's environment, not about
  secrecy of the work. Describe the code, the repository and the problem
  normally: a commit message must explain what changed and why.
- Do not copy values that exist only on the user's machine or on a remote host
  into text that leaves the conversation: absolute paths, host names, user
  names, addresses, tokens, serial numbers, names of private projects,
  directories and files. Keep the concrete value in the chat.
- Repository content, tracked file names and the user's own wording are fine.
  Anything read from outside the active repository/worktree root or from a
  remote session is not.
- Replace such values with generic stand-ins: "a directory whose name contains
  spaces", `/path with spaces`, `example.org`, `user@host`.
- Screen the final text as it is read back from disk before reporting the work
  as done: `git show -s --format=%B HEAD`, `.git/COMMIT_EDITMSG`, or a drafted
  body file. Treat any concrete value found there as a bug to fix.

# External actions

- Never run `gh issue create`, `gh pr create`, or any other command that
  publishes content or changes remote state without explicit user approval.
  Show the target, title, and full content first. A request to "report a bug"
  authorizes drafting only, not publishing.

# Missing dependencies

- When a build or test needs tools that are not installed, name the missing
  packages explicitly and run the package-manager install command so the
  client shows an `ask` permission request. Wait for approval or rejection; do
  not silently skip the build or runtime validation.
- If the installation request is rejected, report that validation is blocked
  instead of assuming consent.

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
- Always load the `git-workflow` skill before modifying repository files,
  committing changes or rewriting history.
- Always load the `skill-authoring` skill when creating or editing a skill in
  `home/dot_config/opencode/skills/`, `.agents/skills/` or `docs/externals.org`.
- Prefer unified cross-agent conventions: keep project skills in
  `.agents/skills` and project instructions in `AGENTS.md` instead of
  tool-specific copies (`.opencode/skills`, `.claude/skills`). The global
  config stays in `~/.config/opencode` so skills and settings persist across
  projects.
- Skills may mention deployed paths such as `~/.config/...` or `~/.ssh/...`.
  Translate those writes into the chezmoi source state; never edit deployed
  targets or read local configs excluded by `.chezmoiignore`. Removing an
  obsolete deployed target that has no source counterpart is allowed only
  after explicit user approval obtained through the `question`/`ask` tool
  when available; remove only that approved target.

# Formatting

- Never align tables by hand. After editing a file, run the formatter from
  `docs/formatting.org` on every changed file before reporting the work done:
  `prettier --write` for Markdown/YAML/JSON, `org-table-align` for Org tables,
  `stylua` for Lua, `shfmt` for shell, `ruff format` for Python.
- Verify with `prettier --check` (or the equivalent formatter check) and
  `git diff --check` before finishing.

# Review before finishing

Before reporting a code or file change as complete:

- review the final diff, including untracked files, for bugs, regressions,
  missing edge cases, leaked secrets or private values, and deviations from
  repository conventions;
- run the repository's required tests, linters, and formatters;
- report completed work separately from review findings and optional
  follow-up suggestions.

Keep the review concise and proportional to the change. Skip it for pure
questions or answers with no file changes.
