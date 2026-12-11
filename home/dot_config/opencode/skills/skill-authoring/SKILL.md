---
name: skill-authoring
description: >-
  Use when creating or updating an OpenCode skill in this repository — writing
  SKILL.md, choosing a skill ID and frontmatter, adding references or scripts,
  or when the user mentions skill-creator, SKILL.md, skill frontmatter or
  autoinvoke. Includes project paths and formatting checks.
---

# Skill authoring

A skill is a directory containing `SKILL.md`, or a flat `*.md` at a discovery
source root. The directory name is the skill ID; frontmatter `name` is only a
display label. Use a lowercase kebab-case ID equal to the directory name.

The Claude `skill-creator` catalog is useful background on progressive
disclosure, but its `init_skill.py` / `package_skill.py` scripts, `allowed-tools`
field and required third-person descriptions are not part of OpenCode V2. Do
not copy them.

## Where skills live

| Kind     | Source                                                             | Notes                                      |
| -------- | ------------------------------------------------------------------ | ------------------------------------------ |
| Local    | `home/dot_config/opencode/skills/<id>/SKILL.md`                    | See the `chezmoi` skill for target mapping |
| Project  | `.agents/skills/<id>/SKILL.md`                                     | Repository-local; shared with other agents |
| External | `docs/externals.org` → `home/.chezmoiexternals/opencode.toml.tmpl` | TerminalSkills and emacs-skills catalogs   |

Edit source files only. For an external skill, add or change its entry in
`docs/externals.org`, never the deployed file. External skills are cached:
after a source change or an upstream push, ask the user to run
`chezmoi apply -R` so the cache is refreshed; a plain apply may reuse it.
`~/.config/opencode/skills` (global) and `.agents/skills` (project) are the
discovery roots we use. OpenCode also reads `.opencode/skills` and
`.claude/skills`, but the project prefers the unified `.agents/skills`; later
sources override earlier ones by ID, so avoid duplicate IDs. See
https://opencode.ai/docs/skills/.

## Frontmatter

All fields are optional at runtime, but a description is required for the
model to discover the skill.

```yaml
---
name: Display Name
description: >-
  Concrete triggers: when to use this skill, which files or commands it
  covers, and phrases the user might say.
metadata:
  opencode/autoinvoke: false
---
```

- `description` is all the model sees when deciding to load the skill. Name
  concrete files, tools and user phrases instead of describing the domain
  generically.
- `metadata.opencode/autoinvoke: false` or `disable-model-invocation: true`
  removes the skill from automatic discovery; it can still be loaded by ID.
  Leave autoinvocation on unless the skill is destructive or explicitly
  user-invoked.
- V2 accepts portability fields such as `license` and `compatibility` but
  does not interpret them; add them only for skills published elsewhere.
- The body is loaded without frontmatter. Paths inside it are relative to the
  skill directory, which is provided to the agent along with a sample of
  supporting files.

## What to put in the body

- Keep procedural knowledge in SKILL.md: when to use, source/target map,
  conventions, verification. Move long reference data to
  `references/<topic>.md` and deterministic helpers to `scripts/`.
- Refer to supporting files explicitly so the agent knows to read them. Do
  not duplicate the same information in SKILL.md and in references.
- Do not restate global rules from `AGENTS.md`, the chezmoi skill or
  `docs/formatting.org` — point to them instead. Skills are loaded in
  addition to those instructions.
- Write imperative, executable instructions. Tool-specific skills should
  use concrete paths and commands; avoid second-person prose such as
  "you should".
- Keep examples that illustrate a general rule generic: use neutral
  placeholders (`some-package`, `some-variable`) instead of the concrete
  package or bug that prompted the edit. Put tool-specific details only in
  the skill for that tool; do not edit a narrow skill to document a general
  rule.
- Never put secrets, decrypted values or local state into a skill.

## Workflow

1. Confirm concrete use cases and trigger phrases with the user if unclear.
2. Choose the ID and location. Check for an existing skill with the same ID in
   local and external sources. For a generic tool skill, prefer an entry in
   `docs/externals.org`.
3. Create the directory and `SKILL.md` with valid YAML frontmatter and an ID
   matching the directory name.
4. Add `references/` or `scripts/` only when they earn their place; delete
   empty example directories.
5. Format and verify (below), show `git diff`, then ask the user to run
   `chezmoi apply`. Follow the full forbidden-command list in `AGENTS.md`
   and the `chezmoi` skill; never run those commands yourself.

## Formatting and checks

`docs/formatting.org` is authoritative.

```sh
prettier --write home/dot_config/opencode/skills/<id>/SKILL.md
prettier --check home/dot_config/opencode/skills/<id>/SKILL.md
python3 scripts/check-skills.py
python3 -c "import yaml,sys; yaml.safe_load(open(sys.argv[1]).read().split('---')[1])" <file>
git diff --check
```

- Markdown, YAML and JSON: `prettier`. It aligns tables, so never align them
  by hand. Keep one trailing newline, no trailing whitespace, LF endings.
- Org sources: align tables with `org-table-align`, not manually. When an Org
  source tangles to a generated file, edit only the Org source.
- Python: `ruff format` / `ruff check`; Lua: `stylua`; shell: `shfmt`.
- `git diff --check` only catches whitespace. `prettier --check` is what
  catches table alignment — run both before reporting the work done.
- `scripts/check-skills.py` validates frontmatter, duplicate IDs, local
  links and prettier formatting; the `check-skills` hook runs it on staged
  skill Markdown files.
- Wrap potentially hanging verification commands in `timeout`; a command
  that waits for a TTY or GUI can otherwise block the agent indefinitely.
- Confirm the ID matches the directory, the description contains triggers,
  and every referenced supporting file exists.

## References

- https://opencode.ai/docs/skills/ — discovery, frontmatter, precedence.
- `AGENTS.md`, `docs/formatting.org`, `docs/externals.org`.
