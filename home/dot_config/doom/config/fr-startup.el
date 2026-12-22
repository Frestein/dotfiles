;;; config/fr-startup.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (not (modulep! :ui doom-dashboard))
  (setopt inhibit-startup-screen t)
  (setopt inhibit-startup-message t)
  (setopt inhibit-startup-echo-area-message (user-login-name))
  (setopt initial-scratch-message "")
  (setopt initial-buffer-choice (lambda () (eshell "γνῶθι σεαυτόν"))))
