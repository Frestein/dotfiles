;;; checkers/jinx/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! jinx
  :hook (doom-first-file . global-jinx-mode)
  :bind (("C-M-$" . jinx-languages)
         ([remap ispell-word] . #'jinx-correct))
  :config
  (setopt jinx-languages "ru_RU en_US")
  (setopt jinx-delay 0.2)
  (setopt global-jinx-modes
          (append
           global-jinx-modes
           '(org-mode)
           (when (modulep! :app telega) '(telega-chat-mode))))

  (after! vertico-multiform
    (add-to-list 'vertico-multiform-categories
                 '(jinx (vertico-grid-annotate . 25))))

  (after! evil-commands
    (keymap-global-set "<remap> <evil-next-flyspell-error>" #'jinx-next)
    (keymap-global-set "<remap> <evil-prev-flyspell-error>" #'jinx-previous))

  ;; I prefer for `point' to end up at the start of the word,
  ;; not just after the end.
  (advice-add 'jinx-next :after (lambda (_) (left-word))))

(add-hook! doom-after-modules-config :append #'fr/jinx--init-map-h)
