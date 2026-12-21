;;; config/fr-startup.el -*- lexical-binding: t; -*-

;; Generated from config.org - do not edit directly.

(when (not (modulep! :ui doom-dashboard))
  (setopt inhibit-startup-screen t)
  (setopt inhibit-startup-message t)
  (setopt inhibit-startup-echo-area-message (user-login-name))
  (setopt initial-scratch-message "")
  (setopt initial-buffer-choice (lambda () (eshell "γνῶθι σεαυτόν"))))
