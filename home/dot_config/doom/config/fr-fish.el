;;; config/fr-fish.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang sh +fish)
  (defun +fish-common-config (mode)
    (when (modulep! :lang sh +fish +lsp)
      (set-eglot-client! mode '("fish-lsp" "start"))
      (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append)

      (defun +fish-eglot-skip-semicolon (orig-fun &rest args)
        (unless (and (eq major-mode 'fish-mode) (= last-command-event 59))
          (apply orig-fun args)))
      (advice-add 'eglot--post-self-insert-hook :around #'+fish-eglot-skip-semicolon)))

  (use-package! fish-mode
    :config
    (+fish-common-config 'fish-mode))

  ;; Use tabs for indentation
  (setq-hook! 'fish-mode-hook
    indent-tabs-mode t
    tab-width 2))
