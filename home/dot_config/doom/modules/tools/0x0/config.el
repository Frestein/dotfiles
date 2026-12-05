;;; tools/0x0/config.el -*- lexical-binding: t; -*-

(use-package! 0x0)

(add-hook! doom-after-modules-config :append #'fr/0x0--init-map-h)
