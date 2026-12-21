;;; config/fr-buffers.el -*- lexical-binding: t; -*-

;; Generated from config.org - do not edit directly.

;; Skip buffers visible on any frame
(setopt switch-to-prev-buffer-skip
        (lambda (_window buffer _bury-or-kill)
          "Non-nil if BUFFER is shown on any visible frame."
          (get-buffer-window buffer 'visible)))
