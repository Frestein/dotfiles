;;; config/fr-buffers.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

;; Skip buffers visible on any frame
(setopt switch-to-prev-buffer-skip
        (lambda (_window buffer _bury-or-kill)
          "Non-nil if BUFFER is shown on any visible frame."
          (get-buffer-window buffer 'visible)))
