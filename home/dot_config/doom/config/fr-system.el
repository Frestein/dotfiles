;;; config/fr-system.el -*- lexical-binding: t; -*-

;; Generated from config.org - do not edit directly.

(use-package! xdg
  :demand t)

(setopt shell-file-name (executable-find "bash"))

(when (executable-find "fish")
  (setopt explicit-shell-file-name (executable-find "fish")))

(when (modulep! :os tty)
  (use-package! kitty-graphics
    :demand t
    :config
    ;; libsixel's img2sixel emits no data on this system, so force
    ;; ImageMagick 7 for Sixel encoding.
    (setopt kitty-graphics-shr-scale 'fit)
    (setopt kitty-graphics-sixel-encoder-program "magick")
    (kitty-graphics-setup)))
