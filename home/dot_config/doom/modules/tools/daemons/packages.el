;;; tools/daemons/packages.el -*- no-byte-compile: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(package! daemons)

(when (modulep! +journalctl)
  (package! journalctl-mode))
