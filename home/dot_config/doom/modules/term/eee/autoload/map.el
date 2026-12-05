;;; term/eee/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/eee--init-map-h ()
  "Initialize eee keybindings."
  (map! :leader
        (:prefix "f"
         :desc "Open directory in yazi" "M" #'ee-yazi)))
