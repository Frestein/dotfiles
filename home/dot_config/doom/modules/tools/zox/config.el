;;; tools/zox/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! zox
  :when (executable-find "zoxide")
  :init
  (add-hook! find-file #'zox-add)

  (after! projectile
    (add-hook! projectile-after-switch-project #'zox-add))
  :config
  (when (modulep! :term eshell)
    (after! eshell
      (require 'zox-eshell)))

  (when (modulep! :completion vertico)
    (after! consult-dir
      (require 'zox-consult))))

(add-hook! doom-after-modules-config :append #'fr/zox--init-map-h)
