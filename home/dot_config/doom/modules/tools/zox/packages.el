;; -*- no-byte-compile: t; -*-
;;; tools/zox/packages.el
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(when (executable-find "zoxide")
  (package! zox :recipe (:host codeberg :repo "Frestein/zox.el")))

;; Doom's eshell module installs eshell-z, which defines `eshell/z' and
;; `pcomplete/z' and tracks directories in its own database.
(when (modulep! :term eshell)
  (package! eshell-z :disable t))
