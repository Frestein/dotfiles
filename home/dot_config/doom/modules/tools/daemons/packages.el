;; -*- no-byte-compile: t; -*-
;;; tools/daemons/packages.el

(package! daemons)

(when (modulep! +journalctl)
  (package! journalctl-mode))
