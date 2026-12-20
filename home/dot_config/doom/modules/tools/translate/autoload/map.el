;;; tools/translate/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/translate-replace ()
  "Translate the current word or active region and replace it."
  (interactive)
  (require 'gt)
  (let ((gt-default-translator
         (clone (alist-get 'google-replace (gt-ensure-plain gt-preset-translators)))))
    (gt-translate)))

;;;###autoload
(defun fr/translate--init-map-h ()
  "Initialize translate keybindings."
  (map! :leader
        (:prefix ("T" . "translate")
         :desc "Translate" "t" #'gt-translate
         :desc "Translate and replace" "r" #'fr/translate-replace
         :desc "Speak" "s" #'gt-speak
         :desc "Menu" "m" #'gt-setup)))
