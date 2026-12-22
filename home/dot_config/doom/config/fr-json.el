;;; config/fr-json.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang json)
  (when (modulep! :lang json +lsp)
    (add-hook 'jsonc-mode-local-vars-hook #'lsp! 'append))

  (add-to-list 'auto-mode-alist '("\\.jsonc\\'" . jsonc-mode))

  ;; Use tabs for indentation
  (setq-hook! '(json-mode-hook json-ts-mode-hook jsonc-mode-hook)
    indent-tabs-mode t
    tab-width 2
    js-indent-level 2))
