;; -*- no-byte-compile: t; -*-
;;; lang/systemd/packages.el
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;; TODO: Adjust when PR will be merged.
;; https://github.com/holomorph/systemd-mode/pull/23
(package! systemd
  :recipe (:host github
           :repo "dadinn/systemd-mode"))
