;;; tools/consult-gh/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/consult-gh--init-map-h ()
  "Initialize consult-gh keybindings."
  (map! :leader
        (:prefix "A"
         :desc "GitHub" "g" #'consult-gh)))
