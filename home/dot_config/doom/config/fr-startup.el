;;; fr-startup.el -*- lexical-binding: t; -*-

(when (not (modulep! :ui doom-dashboard))
  (setopt inhibit-startup-screen t)
  (setopt inhibit-startup-message t)
  (setopt inhibit-startup-echo-area-message (user-login-name))
  (setopt initial-scratch-message "")
  (setopt initial-buffer-choice (lambda () (eshell "γνῶθι σεαυτόν"))))
