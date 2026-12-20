;;; app/ement/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/ement--init-map-h ()
  "Initialize ement keybindings."
  (map! :leader
        (:prefix "A"
                 (:prefix ("e" . "ement")
                          "c" #'ement-connect
                          "l" #'ement-room-list
                          "v" #'ement-room-view))))
