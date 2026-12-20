;;; editor/ripgrep/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/ripgrep--init-map-h ()
  "Initialize ripgrep keybindings."
  (map! :leader
        (:prefix "s"
         (:when (modulep! :completion vertico)
           :desc "Ripgrep" "g" #'consult-ripgrep)
         :desc "Ripgrep (menu)" "G" #'rg-menu)))
