;;; app/qutebrowser/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(setopt browse-url-generic-program (executable-find "qutebrowser"))

(use-package! qutebrowser
  :when (eq window-system 'x)
  :after exwm
  :custom
  (qutebrowser-launcher-backend #'qutebrowser-consult-launcher))
