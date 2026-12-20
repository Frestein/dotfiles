;;; app/pomm/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/pomm--init-map-h ()
  "Initialize pomm keybindings."
  (map! :leader
        (:prefix "o"
         :desc "Third Time" "," #'pomm-third-time
         :desc "Pomodoro" "." #'pomm)
        (:prefix ("P" . "pomm")
                 (:prefix ("t" . "Third Time")
                          "s" #'pomm-third-time-start
                          "S" #'pomm-third-time-stop
                          "t" #'pomm-third-time-switch
                          "o" #'pomm-third-time)
                 (:prefix ("p" . "Pomodoro")
                          "s" #'pomm-start
                          "S" #'pomm-stop
                          "p" #'pomm-pause
                          "o" #'pomm))))
