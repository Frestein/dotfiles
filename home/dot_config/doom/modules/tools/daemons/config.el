;;; tools/daemons/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! daemons)

(use-package! daemons-systemd
  :config
  (setopt daemons-systemd-color t)
  (custom-set-faces!
    '(daemons-systemd-enabled :inherit success)
    '(daemons-systemd-disabled :inherit shadow)
    '(daemons-systemd-alias :inherit font-lock-constant-face)
    '(daemons-systemd-linked :inherit font-lock-constant-face)
    '(daemons-systemd-masked :inherit error)
    '(daemons-systemd-static :inherit font-lock-comment-face)
    '(daemons-systemd-generated :inherit font-lock-doc-face)
    '(daemons-systemd-indirect :inherit shadow)
    '(daemons-systemd-transient :inherit shadow)
    '(daemons-systemd-bad :inherit error)
    '(daemons-systemd-changing :inherit warning)
    '(daemons-systemd-label :inherit bold))

  (when (modulep! :completion vertico)
    (after! embark
      (add-to-list 'embark-keymap-alist
                   '(fr/daemons-service . fr/daemons-consult-action-map))
      (add-to-list 'embark-default-action-overrides
                   '(fr/daemons-service . fr/daemons-consult-status)))))

(use-package! journalctl-mode
  :when (modulep! +journalctl))

(add-hook! doom-after-modules-config :append #'fr/daemons--init-map-h)
