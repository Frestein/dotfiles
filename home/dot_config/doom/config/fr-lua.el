;;; config/fr-lua.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang lua)
  (add-to-list 'auto-mode-alist '("conky\\.conf\\'" . lua-mode))

  ;; Use tabs for indentation
  (setq-hook! '(lua-mode-hook lua-ts-mode-hook)
    indent-tabs-mode t
    tab-width 4
    lua-indent-level 4
    lua-ts-indent-offset 4)

  (when (modulep! :editor format)
    (after! apheleia
      (set-formatter! 'stylua
        '("stylua"
          "--search-parent-directories"
          "--stdin-filepath" filepath
          "-")))))
