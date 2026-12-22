;;; config/fr-telega.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :app telega)
  ;; Autostart
  (fr/start-telega-in-background)

  (after! telega
    (setopt telega-emoji-font-family "Twemoji")

    (advice-add 'telega-server--ensure-build :around
                #'fr/telega-server-ensure-build-a)

    ;; Ignore messages from blocked senders.
    ;; (add-hook 'telega-msg-ignore-predicates
    ;;           (telega-match-gen-predicate 'msg '(sender is-blocked)))

    ;; Use MTProto TgWsProxy
    (when (fboundp 'fr/telega-add-proxy-tgwsproxy)
      (fr/telega-add-proxy-tgwsproxy t))))
