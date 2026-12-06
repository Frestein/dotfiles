;;; lang/systemd/autoload/journalctl.el -*- lexical-binding: t; -*-
;;;###if (modulep! :tools daemons +journalctl)

(defun fr/systemd--journalctl-unit ()
  "Return (UNIT . USER-P) for the current systemd unit buffer."
  (let* ((file (or buffer-file-name
                   (user-error "Buffer is not visiting a unit file")))
         (name (file-name-nondirectory file))
         (dir (file-name-directory file))
         (unit-dir (file-name-nondirectory (directory-file-name dir)))
         (unit (if (string-match-p "\\.conf\\'" name)
                   (if (string-suffix-p ".d" unit-dir)
                       (string-remove-suffix ".d" unit-dir)
                     (user-error "Cannot determine unit from %s" file))
                 name)))
    (unless (string-match-p
             "\\.\\(?:service\\|socket\\|device\\|mount\\|automount\\|swap\\|target\\|path\\|timer\\|slice\\|scope\\)\\'"
             unit)
      (user-error "Not a systemd unit: %s" unit))
    (when (string-match-p "@\\." unit)
      (user-error "Template units have no journal: %s" unit))
    (cons unit (string-match-p "/systemd/user/" file))))

;;;###autoload
(defun fr/systemd-journalctl ()
  "Open journalctl for the unit in the current systemd buffer."
  (interactive)
  (pcase-let ((`(,unit . ,user-p) (fr/systemd--journalctl-unit)))
    (fr/daemons-journalctl-open unit user-p)))
