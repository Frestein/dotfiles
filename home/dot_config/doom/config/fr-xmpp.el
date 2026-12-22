;;; config/fr-xmpp.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :app xmpp)
  (after! jabber
    (when (modulep! :tools pass +auth)
      (defun fr/jabber-set-accout ()
        (setq jabber-account-list
              `(("frestein@jabber.ru"
                 (:password . ,(auth-source-pass-get 'secret "social/jabber.ru/fresteinart@gmail.com"))))))

      (if (daemonp)
          (add-hook! doom-first-input (fr/jabber-set-accout))
        (add-hook! doom-init-ui (fr/jabber-set-accout))))))
