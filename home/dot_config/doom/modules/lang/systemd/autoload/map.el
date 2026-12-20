;;; lang/systemd/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/systemd--init-map-h ()
  "Initialize systemd keybindings."
  (when (modulep! :tools daemons +journalctl)
    (map! :map systemd-mode-map
          :localleader
          :desc "Journal" "j" #'fr/systemd-journalctl)))
