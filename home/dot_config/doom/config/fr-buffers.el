;;; fr-buffers.el -*- lexical-binding: t; -*-

;; Skip buffers visible on any frame
(setopt switch-to-prev-buffer-skip
        (lambda (_window buffer _bury-or-kill)
          "Non-nil if BUFFER is shown on any visible frame."
          (get-buffer-window buffer 'visible)))
