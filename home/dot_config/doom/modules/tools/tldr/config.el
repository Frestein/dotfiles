;;; tools/tldr/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(add-hook! doom-after-modules-config :append #'fr/tldr--init-map-h)
