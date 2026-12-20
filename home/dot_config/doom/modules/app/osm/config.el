;;; app/osm/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! osm
  :config
  (setopt osm-copyright nil))

(add-hook! doom-after-modules-config :append #'fr/osm--init-map-h)
