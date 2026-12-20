;;; app/qutebrowser/doctor.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(unless (executable-find "qutebrowser")
  (warn! "Couldn't find the qutebrowser binary."))
