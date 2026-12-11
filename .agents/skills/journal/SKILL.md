---
name: journal
description: "Use when reading system logs in this dotfiles project, especially user units; never use `journalctl --user -u`."
---

# Journalctl in this project

For generic flag semantics use the global `journalctl` skill. Project-specific
details:

- The user journal is not maintained here (`$XDG_RUNTIME_DIR/systemd/journal`
  is absent), so `journalctl --user` reports no journal files.
- User-unit entries live in the system journal and carry `USER_UNIT=`;
  filter them with `journalctl --user-unit=<name>.service`. See the
  `journalctl` skill for the difference from `-u`.
- Example: `journalctl --user-unit=gpg-load-passphrase.service --no-pager -n 20`
