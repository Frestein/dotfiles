# Communication

- Talk to the user in Russian.
- Write code, comments, documentation, commit messages and other repository
  files in English unless the user explicitly asks for Russian.

# Skills

- Always load the `chezmoi` skill before reading or editing any dotfile in
  the chezmoi repository.
- Always load the `commit` skill before drafting a commit message.
- Skills may mention deployed paths such as `~/.config/...` or `~/.ssh/...`.
  Translate those writes into the chezmoi source state; never edit deployed
  targets or read local configs excluded by `.chezmoiignore`.
