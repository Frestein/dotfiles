;;; tools/chezmoi/autoload/commands.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/chezmoi-status (arg)
  "View output of `chezmoi status' in a status-buffer.
If ARG is non-nil, switch to the status-buffer."
  (interactive "i")
  (let* ((b (get-buffer-create "*chezmoi-status*"))
         (dir (fr/chezmoi--command-directory)))
    (with-current-buffer b
      (setq default-directory dir)
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert
         (chezmoi--locally
          (chezmoi--command-result-output
           (chezmoi--run-command
            (chezmoi--command-line "--no-pager status --use-builtin-diff")))))
        (diff-mode)
        (read-only-mode 1)
        (whitespace-mode 0)))
    (fr/chezmoi--show-buffer b arg)
    b))

;;;###autoload
(defun fr/chezmoi-dired-re-add-marked-files ()
  "Re-add files marked in Dired to source state."
  (interactive)
  (dolist (file (dired-get-marked-files))
    (shell-command (concat chezmoi-command " re-add "
                           (shell-quote-argument file)))))
