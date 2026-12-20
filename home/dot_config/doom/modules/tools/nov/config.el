;;; tools/nov/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! nov
  :mode ("\\.epub\\'" . nov-mode)
  :config
  (setopt nov-save-place-file (concat doom-cache-dir "nov-places")))
