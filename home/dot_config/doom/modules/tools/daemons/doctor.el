;;; tools/daemons/doctor.el -*- lexical-binding: t; -*-

(when (modulep! +journalctl)
  (unless (executable-find "journalctl")
    (warn! "Couldn't find the journalctl binary."))
  (unless (executable-find "systemctl")
    (warn! "Couldn't find the systemctl binary.")))
