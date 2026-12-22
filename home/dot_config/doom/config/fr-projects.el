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
      ;; Fetch the token on demand so it is not kept in the global `fj-token`.
      (defun fr/fj-auth-source-get ()
        "Return the Forgejo token from the password store."
        (auth-source-pass-get
         'secret
         "work/git/codeberg.org/api/frestein@tuta.io/fj.el"))

      (setopt fj-token-use-auth-source t)
      (advice-add #'fj-auth-source-get :override #'fr/fj-auth-source-get))))

(setopt projectile-project-search-path '(("~/Projects/" . 2)))

(map! :leader
      (:prefix "p"
       :desc "Cleanup know projects" "K" #'projectile-cleanup-known-projects))
