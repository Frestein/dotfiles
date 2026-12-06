;;; tools/daemons/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/daemons--init-map-h ()
  "Initialize daemons keybindings."
  (map! :leader
        (:prefix "A"
         :desc "Daemons" "d" #'daemons
         ((:when (modulep! +journalctl))
          :desc "Journalctl" "j" #'journalctl))))
