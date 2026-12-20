;;; app/osm/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/osm--init-map-h ()
  "Initialize osm keybindings."
  (map! :leader
        (:prefix "A"
         :desc "Osm" "m" #'osm-prefix-map)))
