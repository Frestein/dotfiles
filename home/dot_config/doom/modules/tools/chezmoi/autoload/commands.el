;;; tools/chezmoi/autoload/commands.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/chezmoi-status (&optional arg)
  "Show `chezmoi status' in its popup buffer.
With prefix ARG, select the status window.  Upstream `chezmoi-status'
fills the buffer and sets up `special-mode' and refresh."
  (interactive "P")
  (let ((buffer (fr/chezmoi--command-buffer "*chezmoi-status*")))
    (chezmoi-status t)
    (fr/chezmoi--show-buffer buffer arg)
    buffer))
