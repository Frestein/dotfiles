;;; ui/volatile-highlights/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package volatile-highlights
  :hook (doom-after-init . volatile-highlights-mode)
  :config
  (setopt vhl/animation-style 'pulse)

  (when (modulep! :editor evil)
    (vhl/define-extension 'evil 'evil-paste-after 'evil-paste-before
                          'evil-paste-pop)
    (vhl/install-extension 'evil)))
