;;; config/fr-doom.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(setopt doom-theme 'doom-gruvbox)

(custom-theme-set-faces! 'doom-gruvbox
  `(mode-line :background ,(doom-color 'base3) :foreground ,(doom-color 'modeline-fg)))

(setopt which-key-idle-delay 0.2)
(setopt which-key-idle-secondary-delay 0.0)
(setopt which-key-separator " ➜ ")
(setopt which-key-ellipsis "…")
(setopt which-key-max-description-length 40)

;; BUG: https://github.com/justbur/emacs-which-key/issues/345
;; (setopt which-key-show-operator-state-maps t)

(setq doom-reload-command
      (format "%s sync -B -e --aot"
              ;; INFO: /usr/bin/env doesn't exist on Android
              (if (featurep :system 'android)
                  "sh %s"
                "%s")))

(defun fr/current-emacs-is-systemd-service-p ()
  "Check if current Emacs process is started by a systemd user service."
  (let* ((ppid (string-to-number
                (shell-command-to-string
                 (format "ps -o ppid= -p %d" (emacs-pid)))))
         (ppid-cmd (shell-command-to-string
                    (format "ps -o args= -p %d" ppid))))
    (string-match-p "systemd --user" ppid-cmd)))

(defadvice! doom/restart-systemd ()
  "Restart Emacs (use systemd if current process is from a service)."
  :override #'doom/restart
  (interactive)
  (if (fr/current-emacs-is-systemd-service-p)
      (start-process "systemd-restart" nil "systemctl" "--user" "restart" "emacs")
    (unless (fboundp 'restart-emacs)
      (user-error "Cannot restart Emacs 28 or older"))
    (restart-emacs)))
