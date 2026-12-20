;;; tools/blamer/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! blamer
  :config
  (setopt blamer-idle-time 0.4)
  (setopt blamer-max-lines 0)
  (setopt blamer-min-offset 0)
  (setopt blamer-commit-formatter "- %s")

  (custom-set-faces!
    `(blamer-face :foreground ,(doom-color 'comments) :italic true)))

(add-hook! doom-after-modules-config :append #'fr/blamer--init-map-h)
