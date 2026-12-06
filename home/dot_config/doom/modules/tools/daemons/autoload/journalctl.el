;;; tools/daemons/autoload/journalctl.el -*- lexical-binding: t; -*-
;;;###if (modulep! +journalctl)

;; TODO: Drop the local copies once daemons.el releases a public unit-name
;; helper; upstream keeps `daemons-systemd--unit-type-regexp' and
;; `daemons-systemd--unit-name' private and unreleased.
(defconst fr/daemons--unit-type-regexp
  (concat "\\.\\(?:service\\|socket\\|device\\|mount\\|automount\\|swap"
          "\\|target\\|path\\|timer\\|slice\\|scope\\)\\'")
  "Regexp matching a systemd unit type suffix.")

(defun fr/daemons--unit-name (name)
  "Return NAME as a systemd unit name.
Append \".service\" unless NAME already has a unit type suffix."
  (if (string-match-p fr/daemons--unit-type-regexp name)
      name
    (concat name ".service")))

;;;###autoload
(defun fr/daemons-journalctl-open (unit &optional user-p)
  "Open journalctl for UNIT under `journalctl-mode'.
With USER-P, filter with `--user-unit' instead of `--unit'."
  (require 'journalctl-mode)
  ;; TODO: Switch to a public journalctl-mode entry point once one exists;
  ;; `journalctl--run' and `journalctl-current-chunk' are internal.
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
    (fr/daemons-journalctl-open (fr/daemons--unit-name unit)
                                (bound-and-true-p daemons-systemd-is-user))))
