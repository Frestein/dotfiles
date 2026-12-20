;; -*- no-byte-compile: t; -*-
;;; app/qutebrowser/packages.el
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(when (eq window-system 'x)
  (package! qutebrowser
    :recipe (:host github
             :repo "lrustand/qutebrowser.el"
             :files (:defaults "*.py"))))
