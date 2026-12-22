;;; config/fr-emacs-lisp.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(after! elisp-mode
  (map! :map emacs-lisp-mode-map
        :localleader
        (:prefix "e"
         :desc "Evaluate buffer" "b" #'eval-buffer
         :desc "Evaluate region" "r" #'eval-region
         :desc "Load library" "l" #'load-library
         (:when (modulep! :tools eval)
           :desc "Evaluate last" "e" #'eros-eval-last-sexp
           :desc "Inspect last" "i" #'eros-inspect-last-result
           :desc "Evaluate defun" "d" #'eros-eval-defun))))
