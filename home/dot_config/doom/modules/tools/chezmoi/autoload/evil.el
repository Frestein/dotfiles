;;; tools/chezmoi/autoload/evil.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/chezmoi--evil-insert-state-enter ()
  "Run after `evil-insert-state-entry-hook'."
  (chezmoi-template-buffer-display nil (point))
  (remove-hook 'after-change-functions #'chezmoi-template--after-change 1))

;;;###autoload
(defun fr/chezmoi--evil-insert-state-exit ()
  "Run after `evil-insert-state-exit-hook'."
  (chezmoi-template-buffer-display nil)
  (chezmoi-template-buffer-display t)
  (add-hook 'after-change-functions #'chezmoi-template--after-change nil 1))

;;;###autoload
(defun fr/chezmoi--evil-h ()
  (if (and chezmoi-mode (chezmoi--template-file-p (buffer-file-name)))
      (progn
        (add-hook 'evil-insert-state-entry-hook #'fr/chezmoi--evil-insert-state-enter nil 1)
        (add-hook 'evil-insert-state-exit-hook #'fr/chezmoi--evil-insert-state-exit nil 1))
    (progn
      (remove-hook 'evil-insert-state-entry-hook #'fr/chezmoi--evil-insert-state-enter 1)
      (remove-hook 'evil-insert-state-exit-hook #'fr/chezmoi--evil-insert-state-exit 1))))
