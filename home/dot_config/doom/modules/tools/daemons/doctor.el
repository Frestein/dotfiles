;;; tools/daemons/doctor.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(when (modulep! +journalctl)
  (unless (executable-find "journalctl")
    (warn! "Couldn't find the journalctl binary."))
  (unless (executable-find "systemctl")
    (warn! "Couldn't find the systemctl binary.")))
