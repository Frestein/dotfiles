;;; config/fr-common-lisp.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang common-lisp)
  (add-to-list '+lisp-quicklisp-paths (expand-file-name "quicklisp" (xdg-data-home)))

  (after! sly
    (map! :map lisp-mode-map
          :localleader
          (:prefix "e"
                   (:when (modulep! :tools eval)
                     :desc "Evaluate last" "e" #'eros-eval-last-sexp
                     :desc "Inspect last" "i" #'eros-inspect-last-result
                     :desc "Evaluate defun (async)" "f" #'eros-eval-defun)))))
