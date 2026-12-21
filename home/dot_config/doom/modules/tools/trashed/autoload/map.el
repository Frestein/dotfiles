;;; tools/trashed/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/trashed--init-map-h ()
  "Initialize trashed keybindings."
  (map! :leader
        (:prefix "f"
         :desc "Open trash can" "t" #'trashed))

  (when (modulep! :emacs dired)
    (map! :map dired-mode-map
          :n "gt" #'trashed)))
