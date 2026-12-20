;;; tools/chezmoi/doctor.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(unless (executable-find "chezmoi")
  (warn! "Couldn't find the chezmoi binary."))
