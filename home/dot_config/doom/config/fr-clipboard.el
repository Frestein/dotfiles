;;; config/fr-clipboard.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(defun fr/clipboard-owned-p ()
  "Return non-nil when Emacs owns the clipboard."
  (and (fboundp 'gui-backend-selection-owner-p)
       (gui-backend-selection-owner-p 'CLIPBOARD)))

(when (modulep! :os tty)
  ;; Doom's tty clipboard init enables xclip-mode, which does not reach
  ;; the Wayland clipboard from a daemon tty frame.  OSC 52 goes straight
  ;; to the terminal instead.
  (remove-hook 'tty-setup-hook #'doom-init-clipboard-in-tty-emacs-h)

  (defun fr/tty-osc52-cut (text &rest _)
    "Save TEXT to the clipboard, using OSC 52 in tty frames."
    (let ((frame (selected-frame)))
      (if (display-graphic-p frame)
          (gui-select-text text)
        (when select-enable-clipboard
          (send-string-to-terminal
           (format "\e]52;c;%s\a"
                   (base64-encode-string
                    (encode-coding-string text 'utf-8)
                    t))
           frame)))))

  (setq interprogram-cut-function #'fr/tty-osc52-cut)

  ;; Reading an OSC 52 reply would mean competing with kkp for tty input,
  ;; so paste uses the Wayland clipboard directly.
  (defun fr/wl-clipboard-text ()
    "Return text from the Wayland clipboard, or nil.
Do not call this while Emacs owns the clipboard; check
`fr/clipboard-owned-p' first to avoid a deadlock."
    (when (executable-find "wl-paste")
      (with-temp-buffer
        (when (zerop (call-process "wl-paste" nil t nil
                                   "--no-newline" "--type" "text"))
          (let ((text (buffer-string)))
            (unless (string-empty-p text)
              text))))))

  (defun fr/clipboard-paste ()
    "Return clipboard text, or nil when it should come from the kill ring.
Return nil when Emacs owns the clipboard or when the text matches the
top of the kill ring, so callers preserve text properties such as the
Evil yank type."
    (unless (fr/clipboard-owned-p)
      (let ((text (or (fr/wl-clipboard-text)
                      (and (display-graphic-p (selected-frame))
                           (or (and (fboundp 'gui-get-selection)
                                    (or (gui-get-selection 'CLIPBOARD 'UTF8_STRING)
                                        (gui-get-selection 'CLIPBOARD 'STRING)))
                               (and (fboundp 'x-get-clipboard)
                                    (x-get-clipboard)))))))
        (unless (and text kill-ring (string= text (car kill-ring)))
          text))))

  (setq interprogram-paste-function #'fr/clipboard-paste))
