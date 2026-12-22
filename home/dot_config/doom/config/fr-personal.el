;;; config/fr-personal.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(require 'user-identity)

(setopt holiday-general-holidays nil)
(setopt holiday-christian-holidays nil)
(setopt holiday-hebrew-holidays nil)
(setopt holiday-islamic-holidays nil)
(setopt holiday-bahai-holidays nil)
(setopt holiday-oriental-holidays nil)
(setopt holiday-solar-holidays nil)
(setopt holiday-other-holidays
        '((holiday-fixed 1 1 "New Year's Day")
          (holiday-fixed 2 22 "Birthday")
          (holiday-fixed 11 19 "International Men's Day")))
(setopt calendar-holidays holiday-other-holidays)

;;; Emacs

(defun fr/toggle-echo-area-messages ()
  "Toggle the log of recent echo-area messages: the `*Messages*' buffer.
The number of messages retained in that buffer is specified by
the variable `message-log-max'."
  (interactive)
  (if-let* ((win (get-buffer-window (messages-buffer))))
      (quit-window nil win)
    (view-echo-area-messages)))

(when (modulep! :editor evil)
  (after! evil
    (defun fr/evil-insert-after-action (&rest _)
      (run-with-timer 0.01 nil #'evil-insert-state))))

;;; Doom

;; ui/popup

(defun fr/+popup-display-dynamic-side (buffer alist)
  "Display popup BUFFER in a side window, choosing side based on frame width."
  (display-buffer-in-side-window
   buffer (cons `(side . ,(if (>= (frame-width) 120) 'right 'bottom))
                alist)))

(defmacro fr/ignore-args (fn)
  "Return a function that ignores its arguments and calls FN."
  `(lambda (&rest _)
     (funcall ,fn)))

;; Increase how much is read from processes in a single chunk
(setq read-process-output-max (* 4 1024 1024))

(setq process-adaptive-read-buffering nil)

;; Don't ping things that look like domain names.
(setopt ffap-machine-p-known 'reject)

(when (modulep! :app pomm)
  (setopt pomm-work-period 30)
  (setopt pomm-long-break-period 30)
  (setopt pomm-short-break-period 8))

(require 'native-module)
