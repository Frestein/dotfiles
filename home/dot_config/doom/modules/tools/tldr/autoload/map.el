;;; tools/tldr/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/tldr--init-map-h ()
  "Initialize tldr keybindings."
  (map! :leader
        (:prefix "h"
         :desc "TLDR" "t" #'tldr)))
