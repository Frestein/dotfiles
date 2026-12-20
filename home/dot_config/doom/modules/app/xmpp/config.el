;;; app/xmpp/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! jabber
  :config
  ;; Hide credentials
  (when (modulep! :completion vertico)
    (after! marginalia
      (setopt marginalia-censor-variables
              (list
               (concat
                (car marginalia-censor-variables)
                "\\|^jabber-account-list$"))))))
