;;; lang/toml/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defun +toml-common-config (mode)
  (when (modulep! +lsp)
    (when (executable-find "tombi")
      (set-eglot-client! mode '("tombi" "lsp")))
    (when (executable-find "taplo")
      (set-eglot-client! mode '("taplo" "lsp" "stdio")))
    (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append)))

(when (modulep! +tree-sitter)
  (set-tree-sitter! 'conf-toml-mode 'toml-ts-mode 'toml))

(use-package! toml-ts-mode
  :when (and (modulep! +tree-sitter) (treesit-available-p))
  :config
  (+toml-common-config 'toml-ts-mode))

(when (modulep! :editor format)
  (after! apheleia
    (when (executable-find "tombi")
      (set-formatter! 'tombi
        '("tombi" "format" "-")
        :modes '(conf-toml-mode toml-ts-mode)))))
