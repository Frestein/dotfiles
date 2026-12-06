;;; tools/daemons/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/daemons-user ()
  "Open the daemons list for user services."
  (interactive)
  (fr/daemons--open t))

;;;###autoload
(defun fr/daemons-system ()
  "Open the daemons list for system services."
  (interactive)
  (fr/daemons--open nil))

(defun fr/daemons--open (user-p)
  "Open the daemons list, selecting user services when USER-P is non-nil."
  (require 'daemons)
  (if (eq (daemons-init-system-submodule) 'daemons-systemd)
      (setq daemons-systemd-is-user user-p)
    (when user-p
      (user-error "User services require the systemd daemon backend")))
  (call-interactively #'daemons))

;;;###autoload
(defun fr/daemons--init-map-h ()
  "Initialize daemons keybindings."
  (map! :leader
        (:prefix "A"
         :desc "Daemons (user)" "d" #'fr/daemons-user
         :desc "Daemons (system)" "D" #'fr/daemons-system
         ((:when (modulep! +journalctl))
          :desc "Journalctl" "j" #'journalctl)))
  (when (modulep! +journalctl)
    (after! daemons
      (map! :map daemons-mode-map
            :n "J" #'fr/daemons-journalctl)
      (map! :map daemons-output-mode-map
            :n "J" #'fr/daemons-journalctl))))
