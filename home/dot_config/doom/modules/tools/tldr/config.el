;;; tools/tldr/config.el -*- lexical-binding: t; -*-

(add-hook! doom-after-modules-config :append #'fr/tldr--init-map-h)
