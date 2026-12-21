;;; fr-vimrc.el -*- lexical-binding: t; -*-

(when (modulep! :editor evil +vimrc)
  (add-to-list 'auto-mode-alist '("tridactylrc\\'" . vimrc-mode)))
