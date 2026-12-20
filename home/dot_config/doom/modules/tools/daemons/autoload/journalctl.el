;;; tools/daemons/autoload/journalctl.el -*- lexical-binding: t; -*-
;;;###if (modulep! +journalctl)

;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;;;###autoload
(defun fr/daemons-journalctl-open (unit &optional user-p)
  "Open journalctl for UNIT under `journalctl-mode'.
With USER-P, filter with `--user-unit' instead of `--unit'."
  (require 'journalctl-mode)
  ;; journalctl-mode has no public entry point that takes options.
  (let ((opts (append journalctl-default-options
                      (list (format "--%s=%s" (if user-p "user-unit" "unit")
                                    unit)))))
    (setq journalctl-current-chunk 0)
    (journalctl--run opts)
    (transient-setup 'journalctl-transient nil nil :value opts)))

;;;###autoload
(defun fr/daemons-journalctl ()
  "Open journalctl for the daemon at point."
  (interactive)
  (unless (eq (daemons-init-system-submodule) 'daemons-systemd)
    (user-error "Journal viewing requires the systemd daemon backend"))
  (let ((unit (daemons--daemon-at-point)))
    (unless unit
      (user-error "No daemon at point"))
    (fr/daemons-journalctl-open (daemons-systemd--unit-name unit)
                                (bound-and-true-p daemons-systemd-is-user))))
