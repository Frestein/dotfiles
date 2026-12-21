;;; editor/ripgrep/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! rg)

(add-hook! doom-after-modules-config :append #'fr/ripgrep--init-map-h)

(when (modulep! :term ghostel)
  (after! ghostel-compile
    (add-to-list 'ghostel-compile-global-mode-excluded-modes 'rg-mode)))
