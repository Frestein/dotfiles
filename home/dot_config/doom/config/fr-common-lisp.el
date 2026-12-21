;;; config/fr-common-lisp.el -*- lexical-binding: t; -*-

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
