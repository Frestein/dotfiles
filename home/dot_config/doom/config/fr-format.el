;;; config/fr-format.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :editor format +lsp)
  (defcustom +format-with-lsp-disabled-modes
    '(css-mode
      css-ts-mode
      json-mode
      jsonc-mode
      json-ts-mode
      lua-mode
      lua-ts-mode)
    "Major modes in which LSP formatting should be automatically disabled."
    :type '(repeat symbol)
    :group 'apheleia)

  (defun +format-with-lsp--disable-on-enable ()
    "Turn off `+format-with-lsp-mode' when it's activated for certain modes."
    (when (and +format-with-lsp-mode
               (memq major-mode +format-with-lsp-disabled-modes))
      (+format-with-lsp-mode -1)))

  (add-hook! '+format-with-lsp-mode-hook #'+format-with-lsp--disable-on-enable))

(when (modulep! :editor format)
  ;; `apheleia-npx` markers fail to resolve executables on TRAMP hosts;
  ;; strip them for prettier so the direct executable is invoked.
  (after! apheleia
    (dolist (entry apheleia-formatters)
      (when (and (consp entry)
                 (consp (cdr entry))
                 (equal (nth 1 entry) "apheleia-npx")
                 (equal (nth 2 entry) "prettier"))
        (setcdr entry (cddr entry))))))

(when (modulep! :checkers syntax -flymake)
  (defun fr/flycheck-toggle-error-list ()
    "Toggle the error list for the current buffer."
    (interactive)
    (let ((win (get-buffer-window flycheck-error-list-buffer)))
      (if win
          (delete-window win)
        (flycheck-list-errors))))

  (after! flycheck
    (defadvice! fr/flycheck--skip-remote-a (fn &rest args)
      "Call FN with ARGS only in non-remote buffers."
      :around #'flycheck-buffer
      (unless (file-remote-p default-directory)
        (apply fn args))))

  (map! :leader
        (:prefix "x"
         :desc "Toggle flycheck" "x" #'fr/flycheck-toggle-error-list)))

(when (and (modulep! :checkers syntax -flymake)
           (executable-find "typos"))
  (flycheck-def-config-file-var flycheck-typos-toml typos
                                '(".typos.toml" "typos.toml"))

  (flycheck-define-checker typos
    "Spell check with typos."
    :command ("typos" "--format" "brief" source
              (config-file "--config" flycheck-typos-toml))
    :error-patterns
    ((error line-start
            (file-name) ":" line ":" column ": " (message)
            line-end))
    :modes (text-mode prog-mode yaml-mode toml-mode xml-mode
                      org-mode latex-mode typst-ts-mode markdown-mode gfm-mode
                      javascript-mode python-mode emacs-lisp-mode lisp-mode))

  (add-to-list 'flycheck-checkers 'typos))
