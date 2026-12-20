;; -*- no-byte-compile: t; -*-
;;; $DOOMDIR/packages.el
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(when (and (modulep! :tools lsp +eglot)
           (modulep! :lang python +lsp))
  (package! eglot-python-preset))

(when (modulep! :editor evil +vimrc)
  (package! vimrc-mode))

(when (modulep! :editor evil +dial)
  (package! cycle-at-point))

(when (and (modulep! :term eshell)
           (executable-find "atuin"))
  (package! eshell-atuin))

(when (modulep! :lang org)
  (package! org-expose-emphasis-markers)
  (package! org-edna)
  (package! corg)

  (when (modulep! :lang org +contacts)
    (package! org-contacts
      :recipe (:host github
               :repo "emacsmirror/org-contacts")))

  (when (modulep! :lang org +super)
    (package! org-super-agenda))

  (when (modulep! :lang org +roam)
    (package! org-roam-ui)

    (when (modulep! :completion vertico)
      (package! consult-org-roam))

    (when (modulep! :lang org +mem)
      (package! org-mem))))

(when (modulep! :tools magit)
  (when (and (modulep! :tools magit +delta)
             (executable-find "delta"))
    (package! magit-delta))

  (when (modulep! :ui hl-todo)
    (package! magit-todos)))

(when (modulep! :config default +gnupg)
  (package! pinentry))

;; FIX: :os tty declared kkp only for Emacs 32+ while its config uses it
;; below 32.  Fixed upstream in 04349d0c; drop this when the installed
;; modules include that commit.
;; https://github.com/doomemacs/modules/issues/109
(when (< emacs-major-version 32)
  ;; TODO: Drop the recipe once benotn/kkp#39 is merged; it works around
  ;; Evil intercepting KKP's handshake and decoder setup on the first tty
  ;; client (benotn/kkp#38).
  (package! kkp
    :recipe (:host github
             :repo "unship/kkp"
             :branch "fix-evil-esc-filter-crash")))

(when (modulep! :os tty)
  (package! kitty-graphics
    :recipe (:host github
             :repo "cashmeredev/kitty-graphics.el")))

(package! colorful-mode)

;; FIX: since d814805 evil-snipe binds s/S in every buffer, overriding
;; Magit keys; fixed in ca8ff482 (v2.2.0).  Unpin until Doom includes it.
;; https://github.com/hlissner/evil-snipe/issues/103
(unpin! evil-snipe)
