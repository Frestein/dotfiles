;;; config/fr-completion.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :completion corfu)
  (after! corfu
    (setopt corfu-auto nil)
    (setopt corfu-auto-prefix 3)
    (setopt corfu-preselect 'first)))

(when (modulep! :completion corfu)
  (after! corfu
    (defun fr/corfu--comint-history-dwim (direction arg)
      "Handle DIRECTION/ARG in comint/eshell; return non-nil if handled."
      (when (and (or (eq major-mode 'eshell-mode)
                     (derived-mode-p 'comint-mode))
                 (not (and (frame-live-p corfu--frame)
                           (frame-visible-p corfu--frame))))
        (let ((n (or arg 1)))
          (if (derived-mode-p 'comint-mode)
              ;; Comint support
              (let ((cmd (if (eq direction 'next)
                             'comint-next-matching-input-from-input
                           'comint-previous-matching-input-from-input))
                    (opposite (if (eq direction 'next)
                                  'comint-previous-matching-input-from-input
                                'comint-next-matching-input-from-input)))
                (and (not (memq last-command (list cmd opposite)))
                     (> n 1)
                     (setq n (1+ n)))
                (call-interactively cmd)
                (setq this-command cmd))
            ;; Eshell support
            (let ((cmd (if (eq direction 'next)
                           'eshell-next-matching-input-from-input
                         'eshell-previous-matching-input-from-input))
                  (opposite (if (eq direction 'next)
                                'eshell-previous-matching-input-from-input
                              'eshell-next-matching-input-from-input)))
              (and (not (memq last-command (list cmd opposite)))
                   (> n 1)
                   (setq n (1+ n)))
              (call-interactively cmd)
              (setq this-command cmd))))))

    (defadvice! fr/corfu-dabbrev-or-next-a (fn &optional arg)
      :around #'+corfu/dabbrev-or-next
      (interactive "p")
      (or (fr/corfu--comint-history-dwim 'next arg)
          (funcall fn arg)))

    (defadvice! fr/corfu-dabbrev-or-last-a (fn &optional arg)
      :around #'+corfu/dabbrev-or-last
      (interactive "p")
      (or (fr/corfu--comint-history-dwim 'prev arg)
          (funcall fn arg)))))

(use-package! vertico-quick
  :after vertico
  :when (modulep! :completion vertico)
  :config
  (custom-set-faces!
    '(vertico-quick1 :inherit avy-lead-face)
    '(vertico-quick2 :inherit avy-lead-face-0))
  (map! :map vertico-map
        "M-j" #'vertico-quick-jump
        "M-i" #'vertico-quick-insert))

(setq abbrev-file-name (expand-file-name "abbrev.el" doom-user-dir))
(setq save-abbrevs nil)

(add-hook! '(text-mode-hook prog-mode-hook git-commit-mode-hook) #'abbrev-mode)

(defmacro define-abbrev! (table &rest definitions)
  "Expand abbrev DEFINITIONS for the given TABLE.
DEFINITIONS is a sequence of (i) string pairs mapping the
abbreviation to its expansion or (ii) a string and symbol pair
making an abbreviation to a function."
  (declare (indent 1))
  (unless (zerop (% (length definitions) 2))
    (error "Uneven number of key+command pairs"))
  `(if (abbrev-table-p ,table)
       (progn
         ,@(mapcar
            (lambda (pair)
              (let ((abbrev (nth 0 pair))
                    (expansion (nth 1 pair)))
                (if (stringp expansion)
                    `(define-abbrev ,table ,abbrev ,expansion)
                  `(define-abbrev ,table ,abbrev "" ,expansion))))
            (seq-split definitions 2)))
     (error "%s is not an abbrev table" ,table)))

(define-abbrev! global-abbrev-table
  "melinks" "https://linktr.ee/frestein"
  "medot"   "https://codeberg.org/Frestein/dotfiles"
  "megit"   "https://codeberg.org/Frestein"
  "mehub"   "https://github.com/Frestein"
  "meberg"  "https://codeberg.org/Frestein"
  ";links"  "https://linktr.ee/frestein"
  ";dot"    "https://codeberg.org/Frestein/dotfiles"
  ";git"    "https://codeberg.org/Frestein"
  ";hub"    "https://github.com/Frestein"
  ";berg"   "https://codeberg.org/Frestein")

(abbrev-table-put global-abbrev-table
                  :regexp "\\(?:^\\|[\t\s]+\\)\\(?1:[:;_].*\\|.*\\)")

(with-eval-after-load 'text-mode
  (define-abbrev! text-mode-abbrev-table
    ";smile"  "😃"
    ";laugh"  "🤣"
    ";clown"  "🤡"
    ";poo"    "💩"
    ";banana" "🍌"
    ";star"   "⭐")

  (abbrev-table-put text-mode-abbrev-table
                    :regexp "\\(?:^\\|[\t\s]+\\)\\(?1:[:;_].*\\|.*\\)"))

(with-eval-after-load 'org
  (abbrev-table-put org-mode-abbrev-table
                    :regexp "\\(?:^\\|[\t\s]+\\)\\(?1:[:;_].*\\|.*\\)"))

(defvar-local fr/auto-abbrev-table nil
  "Abbrev table for snippets that expand immediately after self-insert.")

(defvar fr/auto-abbrev-empty-table (make-abbrev-table)
  "Empty abbrev table used to isolate automatic expansion.")

(defun fr/auto-abbrev-expand-h ()
  "Expand an auto-abbrev after self-insertion."
  (when (and abbrev-mode fr/auto-abbrev-table)
    (let ((local-abbrev-table fr/auto-abbrev-table)
          (global-abbrev-table fr/auto-abbrev-empty-table))
      (expand-abbrev))))

(add-hook 'post-self-insert-hook #'fr/auto-abbrev-expand-h)

(defun fr/auto-abbrev-make-table (em-dash-enable-function)
  "Return an auto-expanding typography abbrev table using EM-DASH-ENABLE-FUNCTION.
EM-DASH-ENABLE-FUNCTION is used as the `:enable-function' property
of the em dash abbrev."
  (let ((table (make-abbrev-table)))
    (abbrev-table-put table :regexp "\\(?1:;.\\|<<\\|>>\\|--\\)")
    (abbrev-table-put table :case-fixed t)
    (dolist (vowel (string-to-list "аеиоуыэюя"))
      (define-abbrev table
        (string ?\; vowel)
        (string vowel ?\u0301)))
    (define-abbrev table "<<" "«")
    (define-abbrev table ">>" "»")
    (define-abbrev table "--" "—" nil
      :enable-function em-dash-enable-function)
    table))

(defun fr/text-auto-abbrev-em-dash-enabled-p ()
  "Return non-nil if an em dash may expand in the current text buffer."
  (not (and (derived-mode-p 'org-mode)
            (or (org-in-src-block-p)
                (org-in-verbatim-emphasis)))))

(defvar fr/text-auto-abbrev-table nil
  "Auto-expanding abbrev table for text and Org buffers.")

(setq fr/text-auto-abbrev-table
      (fr/auto-abbrev-make-table #'fr/text-auto-abbrev-em-dash-enabled-p))

(setq-hook! '(text-mode-hook org-mode-hook)
  fr/auto-abbrev-table fr/text-auto-abbrev-table)

(map! :i "C-c u" #'unexpand-abbrev)
