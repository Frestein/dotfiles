;;; tools/emureader/config.el -*- lexical-binding: t; -*-

(use-package! emureader
  :hook (emureader-mode . (lambda () (hl-line-mode 0))))
