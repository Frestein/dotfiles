;;; config/fr-vimrc.el -*- lexical-binding: t; -*-

;; Generated from config.org - do not edit directly.

(when (modulep! :editor evil +vimrc)
  (add-to-list 'auto-mode-alist '("tridactylrc\\'" . vimrc-mode)))
