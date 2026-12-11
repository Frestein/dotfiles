---
name: systemd
description: >-
  Use when writing or debugging systemd user units, timers, path units or
  drop-ins in this repository — adding a service, enabling a timer, reading
  logs, hardening a unit, or fixing a failed user service. Covers
  `systemctl --user`, `journalctl --user-unit=` and `systemd-analyze`.
---

# systemd user units

Every unit for this machine is deployed to `~/.config/systemd/user/`.
Manage them with `systemctl --user`; never write to `/etc/systemd/system/`
or use `sudo systemctl` for them.

## Before editing

- Resolve and read the source unit instead of the deployed one:

  ```sh
  chezmoi source-path ~/.config/systemd/user/<name>
  ```

  Follow the `chezmoi` skill for applying changes.

- Check syntax with:

  ```sh
  systemd-analyze verify "$(chezmoi source-path ~/.config/systemd/user/<name>.service)"
  ```

- Reload with `systemctl --user daemon-reload`, then
  `systemctl --user enable --now <name>.service` (or `.timer`).
- Read logs with `journalctl --user-unit=<name>.service -f`. `--user` only
  selects the journal; `-u` matches system units and will not find a user
  unit. See the `journalctl` skill for details.

## Service units

```ini
# ~/.config/systemd/user/example.service
[Unit]
Description=Example background service
After=network-online.target
Wants=network-online.target

[Service]
Type=exec
ExecStart=%h/.local/bin/example
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
```

- `%h` is the home directory, `%t` the per-user runtime directory: see
  [rclone-gdrive@.service](../../../systemd/user/rclone-gdrive@.service) for
  an instance unit using both.
- `Type=exec` reports a binary that cannot start; `Type=simple` does not.
  Use `Type=oneshot` for jobs triggered by a timer.
- `Wants=` is a soft dependency, `Requires=` a hard one. `After=` only orders
  startup; it does not pull the other unit in.
- Do not put secrets in a unit that lives in dotfiles. Point `EnvironmentFile=`
  at a separate private (mode 0600), encrypted file.
- Hardening options such as `NoNewPrivileges=true`, `PrivateTmp=true` and
  `ProtectSystem=strict` need matching `ReadWritePaths=` entries. Do not add
  `User=` to a user unit.

## Timers and path units

Timers replace cron: [check-disk-usage.timer](../../../systemd/user/check-disk-usage.timer)
uses `OnCalendar=*:0/30` with `Persistent=true`. A timer starts a service of
the same basename:

```ini
# ~/.config/systemd/user/backup.timer
[Unit]
Description=Nightly backup

[Timer]
OnCalendar=*-*-* 03:00:00
RandomizedDelaySec=10min
Persistent=true

[Install]
WantedBy=timers.target
```

- Enable the timer, not the service: `systemctl --user enable --now backup.timer`.
- Validate expressions with `systemd-analyze calendar "Mon..Fri *-*-* 03:00"`.
- `Persistent=true` runs a missed job at next login.
- `OnCalendar` uses the local timezone.
- Path units watch files instead:
  [mako-reload.path](../../../systemd/user/mako-reload.path) uses
  `PathModified=%h/.config/mako/config` and `WantedBy=graphical-session.target`.

## Drop-ins and failures

- Never edit vendor units under `/usr/lib/systemd/system/`. Keep overrides as
  source files such as
  [waybar.service.d/override.conf](../../../systemd/user/waybar.service.d/override.conf),
  mirroring what `systemctl --user edit <unit>` would create.
- `systemctl --user --failed` lists failed units; fix the cause before
  `systemctl --user reset-failed`.
- After too many fast failures systemd stops retrying; tune
  `StartLimitBurst=` / `StartLimitIntervalSec=` only when the restart policy
  really needs it.

## Guidelines

- `Restart=on-failure` lets an app exit cleanly on purpose; `Restart=always`
  also restarts after a normal stop request from the app.
- Log to stdout/stderr; keep the journal persistent only if the system journal
  is configured for it.
- Prefer a timer over a long-running sleep loop.
- This skill is derived from TerminalSkills/systemd (Apache-2.0), adapted for
  user units and the chezmoi source-state workflow.
