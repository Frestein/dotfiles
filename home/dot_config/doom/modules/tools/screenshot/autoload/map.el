;;; tools/screenshot/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/screenshot--init-map-h ()
  "Initialize screenshot keybindings."
  (map! :leader
        (:prefix "c"
         :desc "Screenshot code" "S" #'screenshot)))
