;;; config/fr-evil-dial.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :editor evil +dial)
  (defvar fr/cycle-at-point-global
    '((:data ("yes" "no") :case-fold t)
      (:data ("Yes" "No") :case-fold t)
      (:data ("True" "False") :case-fold t)
      (:data ("Enable" "Disable") :case-fold t)
      (:data ("enable" "disable") :case-fold t))
    "Cycle groups available in every programming buffer.")

  (defvar fr/cycle-at-point-groups
    '((lua-mode    (:data ("==" "~=")))
      (lua-ts-mode (:data ("==" "~="))))
    "Per-mode cycle groups, prepended to `fr/cycle-at-point-global'.")

  (defun fr/cycle-at-point--setup-h ()
    "Compose `cycle-at-point-list' for the current buffer."
    (when (derived-mode-p 'prog-mode 'conf-mode)
      (require 'cycle-at-point)
      (setq cycle-at-point-list
            (append (alist-get major-mode fr/cycle-at-point-groups)
                    fr/cycle-at-point-global
                    (cycle-at-point-preset nil t)))))

  (add-hook 'after-change-major-mode-hook #'fr/cycle-at-point--setup-h)

  (defun fr/cycle-at-point--standalone-p (beg end)
    "Return non-nil if BEG..END is not punctuation inside a symbol."
    (let ((symbol-syntax-p (lambda (char)
                             (memq (char-syntax char) '(?_ ?w)))))
      (or (/= end (1+ beg))
          (not (funcall symbol-syntax-p (char-after beg)))
          (not (funcall symbol-syntax-p (or (char-before beg) ?\s)))
          (not (funcall symbol-syntax-p (or (char-after end) ?\s))))))

  (defun fr/cycle-at-point-forward (&optional arg)
    "Cycle word at point, or first cyclable word forward on current line.
With prefix ARG, cycle backwards if ARG is negative.
Return non-nil if a word was cycled."
    (interactive "p")
    (let* ((orig-pos (point))
           (line-end (line-end-position))
           (cycle-data (cycle-at-point--impl-cycle-get-data-for-mode))
           found new-pos)
      (cond
       ((null cycle-data)
        (condition-case nil
            (progn (cycle-at-point arg) t)
          (error nil)))
       (t
        (save-excursion
          (goto-char orig-pos)
          (while (and (not found) (< (point) line-end))
            (pcase-let ((`(,words . (,beg . ,end))
                         (cycle-at-point--cycle-words cycle-data)))
              (if (and words (fr/cycle-at-point--standalone-p beg end))
                  (setq found t new-pos beg)
                (forward-char 1)))))
        (when found
          (goto-char new-pos)
          (cycle-at-point arg)
          t)))))

  (defun fr/case--words (string)
    "Split STRING into lowercase words at case and separator boundaries."
    (let* ((case-fold-search nil)
           (string (replace-regexp-in-string
                    "\\([[:lower:][:digit:]]\\)\\([[:upper:]]\\)"
                    "\\1_\\2" string)))
      (mapcar #'downcase (split-string string "[_-]+" t))))

  (defun fr/case--rotate (choices word)
    "Rotate CHOICES so WORD is last, as `recomplete' expects."
    (if-let* ((pos (seq-position choices word)))
        (append (seq-drop choices (1+ pos)) (seq-take choices (1+ pos)))
      choices))

  (defun fr/case--bounds ()
    "Return bounds of the symbol at point, spanning -_ separated words."
    (when-let* ((range (bounds-of-thing-at-point 'symbol)))
      (let ((beg (car range))
            (end (cdr range))
            prev)
        ;; Extend backward over separators into the previous word.
        (while (and (memq (char-before beg) '(?- ?_))
                    (not (eq prev beg)))
          (setq prev beg)
          (let ((prev-range
                 (save-excursion
                   (goto-char (max (point-min) (- beg 2)))
                   (bounds-of-thing-at-point 'symbol))))
            (when (and prev-range (= (cdr prev-range) (1- beg)))
              (setq beg (car prev-range)))))
        ;; Extend forward over separators into the next word.
        (setq prev nil)
        (while (and (memq (char-after end) '(?- ?_))
                    (not (eq prev end)))
          (setq prev end)
          (let ((next-range
                 (save-excursion
                   (goto-char (min (point-max) (+ end 2)))
                   (bounds-of-thing-at-point 'symbol))))
            (when (and next-range (= (car next-range) (1+ end)))
              (setq end (cdr next-range)))))
        ;; Keep surrounding separators outside the cycle.
        (save-excursion
          (goto-char beg)
          (skip-chars-forward "-_" end)
          (setq beg (point))
          (goto-char end)
          (skip-chars-backward "-_" beg)
          (setq end (point)))
        (when (< beg end) (cons beg end)))))

  (defun fr/cycle-case (&optional arg)
    "Cycle the case style of the symbol at point.
With prefix ARG, cycle backwards if ARG is negative."
    (interactive "p")
    (let ((range (fr/case--bounds)))
      (unless range (user-error "No symbol under cursor"))
      (let ((beg (car range))
            (end (cdr range)))
        (let* ((word (buffer-substring-no-properties beg end))
               (choices (fr/case--rotate
                         (delete-dups
                          (let* ((words (fr/case--words word))
                                 (snake (string-join words "_")))
                            (list (concat (car words)
                                          (mapconcat #'capitalize (cdr words) ""))
                                  (mapconcat #'capitalize words "")
                                  (string-join words "-")
                                  snake
                                  (upcase snake))))
                         word))
               (next (if (< (or arg 1) 0)
                         (nth (max 0 (- (length choices) 2)) choices)
                       (car choices))))
          (unless (equal next word)
            (delete-region beg end)
            (insert next))
          (message "%s" (string-join choices " → "))))))

  (defun fr/increment-dispatch ()
    "Increment number at point, else cycle word or case forward."
    (interactive)
    (let ((tick (buffer-modified-tick)))
      (let ((inhibit-message t))
        (call-interactively #'evil-numbers/inc-at-pt))
      (when (= tick (buffer-modified-tick))
        (unless (fr/cycle-at-point-forward 1)
          (fr/cycle-case 1)))))

  (defun fr/decrement-dispatch ()
    "Decrement number at point, else cycle word or case backward."
    (interactive)
    (let ((tick (buffer-modified-tick)))
      (let ((inhibit-message t))
        (call-interactively #'evil-numbers/dec-at-pt))
      (when (= tick (buffer-modified-tick))
        (unless (fr/cycle-at-point-forward -1)
          (fr/cycle-case -1)))))

  (map! :n "C-a" #'fr/increment-dispatch
        :v "C-a" #'evil-numbers/inc-at-pt-incremental
        :v "C-S-a" #'evil-numbers/inc-at-pt
        :n "C-x" #'fr/decrement-dispatch
        :v "C-x" #'evil-numbers/dec-at-pt-incremental))
