;;; editor/ialign/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! ialign
  :config
  (map! :map evil-normal-state-map
        "ga" #'ialign))
