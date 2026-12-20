;;; tools/blamer/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/blamer--init-map-h ()
  "Initialize blamer keybindings."
  (map! :leader
        (:prefix "t"
         :desc "Blamer mode" "B" #'global-blamer-mode)))
