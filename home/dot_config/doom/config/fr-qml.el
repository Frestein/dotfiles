;;; config/fr-qml.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang qt)
  (defun +qt-common-config (mode)
    (when (modulep! :lang qt +lsp)
      (if (and (not (executable-find "qmlls"))
               (executable-find "qmlls6"))
          (set-eglot-client! mode '("qmlls6"))
        (set-eglot-client! mode '("qmlls")))
      (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append))))
