;;; config/fr-projects.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(add-to-list 'auto-mode-alist
             '("/\\.?config/git/.*\\'" . gitconfig-mode))

(after! git-commit
  (setopt git-commit-summary-max-length 72)
  (add-hook! 'git-commit-mode-hook
    (setopt-local fill-column 72)))

(when (modulep! :tools fj)
  (after! fj
    (setopt fj-user "Frestein")

    (when (modulep! :tools pass +auth)
      (setopt fj-token-use-auth-source nil)

      (defun fr/fj-set-token ()
        (setq fj-token (auth-source-pass-get 'secret "work/git/codeberg.org/api/frestein@tuta.io/fj.el")))

      (if (daemonp)
          (add-hook! doom-first-input (fr/fj-set-token))
        (add-hook! doom-init-ui (fr/fj-set-token))))))

(setopt projectile-project-search-path '(("~/Projects/" . 2)))

(map! :leader
      (:prefix "p"
       :desc "Cleanup know projects" "K" #'projectile-cleanup-known-projects))
