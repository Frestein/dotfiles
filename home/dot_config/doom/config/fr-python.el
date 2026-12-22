;;; config/fr-python.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang python)
  (setopt python-check-command "ruff check")

  (map! :map python-base-mode-map
        :localleader
        :desc "Check" "c" #'python-check))

(use-package! eglot-python-preset
  :when (and (modulep! :tools lsp +eglot)
             (modulep! :lang python +lsp))
  :config
  (setopt eglot-python-preset-auto-setup nil)
  (setopt eglot-python-preset-lsp-server 'rass)
  (setopt eglot-python-preset-rass-tools '(ty ruff)))
