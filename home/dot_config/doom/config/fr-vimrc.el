;;; config/fr-vimrc.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :editor evil +vimrc)
  (add-to-list 'auto-mode-alist '("tridactylrc\\'" . vimrc-mode)))
