;;; config/fr-biome.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :tools biome)
  (after! biome
    (require 'biome-coords)
    (setopt biome-query-coords fr/biome-query-coords)))
