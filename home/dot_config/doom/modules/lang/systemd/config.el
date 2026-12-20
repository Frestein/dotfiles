;;; lang/systemd/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defun +systemd-common-config (mode)
  (when (modulep! +lsp)
    (set-eglot-client! mode '("systemd-lsp"))
    (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append)))

(use-package! systemd
  :config
  (+systemd-common-config 'systemd-mode))

(add-hook! doom-after-modules-config :append #'fr/systemd--init-map-h)
