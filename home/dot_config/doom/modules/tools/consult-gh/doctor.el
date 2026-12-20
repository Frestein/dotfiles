;;; tools/consult-gh/doctor.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(unless (modulep! :completion vertico)
  (warn! "This module requires (:completion vertico)."))

(unless (modulep! :lang markdown)
  (warn! "This module requires (:lang markdown)."))

(unless (executable-find "gh")
  (warn! "Couldn't find the GitHub CLI binary."))
