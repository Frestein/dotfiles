;;; app/youtube/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! yeetube
  :config
  (setopt yeetube-download-directory (concat (xdg-user-dir "DOWNLOAD") "/yeetube"))
  (setq yeetube-invidious-instances '("inv.nadeko.net"))
  (setq-default yeetube-mpv-video-quality "1080"))

(add-hook! doom-after-modules-config :append #'fr/youtube--init-map-h)
