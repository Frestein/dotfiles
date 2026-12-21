;;; ui/frames-only/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! frames-only-mode
  :hook (doom-after-init . frames-only-mode)
  :config
  (when (modulep! +remap)
    (frames-only-mode-remap-common-window-split-keybindings)))
