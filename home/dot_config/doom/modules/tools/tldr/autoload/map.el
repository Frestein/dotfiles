;;; tools/tldr/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/tldr--init-map-h ()
  "Initialize tldr keybindings."
  (map! :leader
        (:prefix "h"
         :desc "TLDR" "t" #'tldr)))
