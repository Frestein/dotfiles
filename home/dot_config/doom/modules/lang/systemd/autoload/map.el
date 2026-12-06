;;; lang/systemd/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/systemd--init-map-h ()
  "Initialize systemd keybindings."
  (when (modulep! :tools daemons +journalctl)
    (map! :map systemd-mode-map
          :localleader
          :desc "Journal" "j" #'fr/systemd-journalctl)))
