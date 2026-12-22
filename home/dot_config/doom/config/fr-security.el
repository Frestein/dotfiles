;;; config/fr-security.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(setopt epg-gpg-home-directory (getenv "GNUPGHOME")) ;; Respect XDG Base Directory Specification
(setq epa-file-encrypt-to '("62AC23D90D0FF74BBF6CB3B9FD0E948816D7FF43")) ;; Personal PGP Key Fingerprint
(setopt plstore-encrypt-to '("62AC23D90D0FF74BBF6CB3B9FD0E948816D7FF43")) ;; Personal PGP Key Fingerprint

(setq epa-armor t) ;; Use ASCII Armor for encryption
(setopt epa-file-name-regexp "\\.\\(gpg\\|asc\\)\\(~\\|\\.~[0-9]+~\\)?\\'") ;; Support auto encrypt/decrypt for .gpg and .asc files

(when (modulep! :config default)
  (after! xdg
    ;; Override Doom's default auth-sources.
    (setopt auth-sources (list (concat (xdg-config-home) "/authinfo")
                               (file-name-concat doom-profile-state-dir "authinfo.gpg")))))

(when (modulep! :config default +gnupg)
  ;; Use Emacs as front-end for pinentry
  (use-package! pinentry
    :hook (doom-after-init . pinentry-start)))

(when (modulep! :tools pass)
  ;; INFO: Do not backup gopass files.
  (when (executable-find "gopass")
    (setopt backup-enable-predicate
            (lambda (name)
              (if (string-match-p "/dev/shm/gopass" name)
                  nil
                (normal-backup-enable-predicate name)))))

  (use-package! password-store
    :config
    (when (executable-find "gopass")
      (setq password-store-executable (executable-find "gopass"))))

  (use-package! pass
    :config
    (setopt pass-show-keybindings nil)

    (set-popup-rule! "^\\*Password-Store"
      :actions '(fr/+popup-display-dynamic-side)
      :slot 20 :height 0.5 :width 0.5 :select t :quit nil)
    (set-popup-rule! '(major-mode . pass-view-mode)
      :actions '(fr/+popup-display-dynamic-side)
      :slot 20 :height 0.5 :width 0.5 :select t :quit t :ttl 0)

    ;; Prevent persp from displaying the file in the selected window before
    ;; `find-file' hands it to `display-buffer'.
    (when (modulep! :ui workspaces)
      (setq-hook! 'pass-view-mode-hook
        persp-add-buffer-on-find-file nil))

    (+popup-cleanup-rules-h)

    (map! :map pass-view-mode-map
          :n "t" #'pass-view-toggle-password
          :n "c" #'pass-view-copy-password
          :n "C" #'pass-view-copy-token
          :n "Q" #'pass-view-qrcode
          :n "q" #'+popup/close))

  (map! :leader
        (:prefix "s"
         "P" nil))

  (map! :leader
        (:prefix "A"
         :desc "Pass" "p" #'pass)
        (:prefix "s"
         (:prefix "P"
          :desc "Username" "u" #'+pass/copy-user
          :desc "Password" "p" #'+pass/consult))))

(setopt gnutls-verify-error t) ; Prompts user if there are certificate issues
(setopt tls-checktrust t)      ; Ensure SSL/TLS connections undergo trust verification
