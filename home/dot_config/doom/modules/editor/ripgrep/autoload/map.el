;;; editor/ripgrep/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/ripgrep--init-map-h ()
  "Initialize ripgrep keybindings."
  (map! :leader
        (:prefix "s"
         :desc "Ripgrep (menu)" "G" #'rg-menu)))
