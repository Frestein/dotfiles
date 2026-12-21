;;; config/fr-telega.el -*- lexical-binding: t; -*-

;; Generated from config.org - do not edit directly.

(when (modulep! :app telega)
  ;; Autostart
  (fr/start-telega-in-background)

  (after! telega
    (setopt telega-emoji-font-family "Twemoji")

    (advice-add 'telega-server--ensure-build :around
                #'fr/telega-server-ensure-build-a)

    ;; Use MTProto TgWsProxy
    (when (fboundp 'fr/telega-add-proxy-tgwsproxy)
      (fr/telega-add-proxy-tgwsproxy t))

    ;; Ignore messages from blocked senders.
    ;; (add-hook 'telega-msg-ignore-predicates
    ;;           (telega-match-gen-predicate 'msg '(sender is-blocked)))
    ))
