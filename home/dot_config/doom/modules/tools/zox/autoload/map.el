;;; tools/zox/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/zox--init-map-h ()
  "Initialize zox keybindings."
  (map! :n "gZ" #'zox-find-file)

  (map! :leader
        (:prefix "f"
         :desc "Zoxide" "z" #'zox-find-file))

  (after! dired
    (require 'zox-dired)
    (map! :map dired-mode-map
          :n "z"  nil
          :n "zz" #'zox-dired-jump
          :n "za" #'zox-dired-add
          :n "zr" #'zox-dired-remove))

  (after! dirvish
    (map! :map dirvish-mode-map
          :n "z"  nil
          :n "zz" #'zox-dired-jump
          :n "za" #'zox-dired-add
          :n "zr" #'zox-dired-remove)))
