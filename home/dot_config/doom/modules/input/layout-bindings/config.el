;;; input/layout-bindings/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! char-fold
  :custom
  (char-fold-symmetric t)
  (search-default-mode #'char-fold-to-regexp))

(load! "autoload/layout-bindings")

(setopt layout-bindings-input-method "russian-computer"
        layout-bindings-modifiers '(control meta super))

(layout-bindings-restart)

(global-set-key (kbd "M-W") #'layout-bindings-translate-word)
