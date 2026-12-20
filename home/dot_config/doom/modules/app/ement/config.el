;;; app/ement/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! ement
  :config
  (setopt ement-sessions-file (expand-file-name "ement.el" doom-cache-dir))
  (setopt ement-save-sessions t)
  (setopt ement-room-send-message-filter #'ement-room-send-org-filter)
  (setq ement-notify-dbus-p nil))

(add-hook! doom-after-modules-config :append #'fr/ement--init-map-h)
