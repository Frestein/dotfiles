;;; tools/daemons/config.el -*- lexical-binding: t; -*-

(use-package! daemons)

(use-package! journalctl-mode
  :when (modulep! +journalctl))

(add-hook! doom-after-modules-config :append #'fr/daemons--init-map-h)
