;;; tools/0x0/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! 0x0)

(add-hook! doom-after-modules-config :append #'fr/0x0--init-map-h)
