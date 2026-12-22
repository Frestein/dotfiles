;;; config/fr-css.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang web +tree-sitter)
  (setq-hook! '(css-mode-hook css-ts-mode-hook)
    indent-tabs-mode t
    tab-width 2
    css-indent-offset 2))
