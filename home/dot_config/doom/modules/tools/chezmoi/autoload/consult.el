;;; tools/chezmoi/autoload/consult.el -*- lexical-binding: t; -*-
;;;###if (modulep! :completion vertico)

;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;;;###autoload
(defun fr/chezmoi-ripgrep ()
  "Perform a ripgrep search in the current chezmoi source directory."
  (interactive)
  (let ((dir (fr/chezmoi-source-dir)))
    (unless (file-directory-p dir)
      (user-error "Chezmoi directory doesn't exist (%s)"
                  (abbreviate-file-name dir)))
    (consult-ripgrep dir)))
