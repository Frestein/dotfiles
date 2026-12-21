;;; config/fr-css.el -*- lexical-binding: t; -*-

;; Generated from config.org - do not edit directly.

(when (modulep! :lang web +tree-sitter)
  (setq-hook! '(css-mode-hook css-ts-mode-hook)
    indent-tabs-mode t
    tab-width 2
    css-indent-offset 2))
