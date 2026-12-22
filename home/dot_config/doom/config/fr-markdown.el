;;; config/fr-markdown.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(custom-theme-set-faces! 'doom-gruvbox
  '(markdown-header-face-1 :inherit outline-1)
  '(markdown-header-face-2 :inherit outline-2)
  '(markdown-header-face-3 :inherit outline-3)
  '(markdown-header-face-4 :inherit outline-4)
  '(markdown-header-face-5 :inherit outline-5)
  '(markdown-header-face-6 :inherit outline-6))

(when (modulep! :lang markdown)
  ;; Add strict rule only for README.md
  (setq auto-mode-alist (assoc-delete-all "/README\\(?:\\.md\\)?\\'" auto-mode-alist))
  (add-to-list 'auto-mode-alist '("/README\\.md\\'" . gfm-mode)))
