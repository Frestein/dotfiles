;;; tools/consult-gh/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! consult-gh
  :after consult
  :custom
  (consult-gh-default-clone-directory "~/Projects/git")
  (consult-gh-show-preview t)
  (consult-gh-preview-key "C-o")
  (consult-gh-group-dashboard-by :reason)
  :config
  ;; Remember visited orgs and repos across sessions
  (if (bound-and-true-p savehist-loaded)
      (lambda()
        (add-to-list 'savehist-additional-variables 'consult-gh--known-orgs-list)
        (add-to-list 'savehist-additional-variables 'consult-gh--known-repos-list))
    (add-hook 'savehist-mode-hook
              (lambda()
                (add-to-list 'savehist-additional-variables 'consult-gh--known-orgs-list)
                (add-to-list 'savehist-additional-variables 'consult-gh--known-repos-list)))))

(use-package! consult-gh-transient
  :after consult-gh
  :custom
  (consult-gh-default-interactive-command #'consult-gh-transient))

(use-package! consult-gh-embark
  :after (consult-gh embark embark-consult)
  :config
  (consult-gh-embark-mode t))

(use-package! consult-gh-forge
  :when (modulep! :tools magit +forge)
  :after (consult-gh magit forge)
  :config
  (consult-gh-forge-mode t))

(use-package! consult-gh-nerd-icons
  :when (modulep! +icons)
  :after consult-gh
  :config
  (consult-gh-nerd-icons-mode t))

(add-hook! doom-after-modules-config :append #'fr/consult-gh--init-map-h)
