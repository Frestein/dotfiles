;;; ui/colorful/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/colorful--init-map-h ()
  "Initialize colorful keybindings."
  (map! :leader
        (:prefix "t"
         :desc "Colorful mode" "C" #'global-colorful-mode)))
