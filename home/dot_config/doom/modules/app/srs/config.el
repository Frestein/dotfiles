;;; app/srs/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! org-srs
  :after org)

(use-package! org-srs
  :after org
  :when (eq system-type 'android)
  :custom
  (org-srs-item-confirm #'org-srs-item-confirm-command)
  :config
  (org-srs-ui-mode t))

(add-hook! doom-after-modules-config :append #'fr/srs--init-map-h)
