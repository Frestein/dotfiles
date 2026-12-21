;;; init.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(doom! :input
       layout-bindings

       :completion
       (corfu +orderless +dabbrev +icons)
       (vertico +icons)

       :ui
       doom
       hl-todo
       ligatures
       modeline
       ophints
       (popup +defaults)
       (smooth-scroll +interpolate)
       smart-cursor
       ;; tabs
       unicode
       (vc-gutter +pretty)
       volatile-highlights
       workspaces
       (zen +focus)

       :editor
       (evil +everywhere +vimrc +dial)
       file-templates
       fold
       (format +lsp +onsave)
       ;; lispy
       multiple-cursors
       drag-stuff
       ialign
       snippets
       (symex +ide)
       (whitespace +guess +trim)
       word-wrap
       ripgrep

       :emacs
       (dired +icons +dirvish)
       electric
       eww
       (ibuffer +icons)
       tramp
       undo
       vc

       :term
       eshell
       (ghostel +everywhere)

       :checkers
       (syntax +icons)
       jinx

       :tools
       agent
       ;; biome
       ;; blamer
       debugger
       (daemons +journalctl)
       ;; disk-usage
       chezmoi
       ;; fj
       ;; 0x0
       (eval +overlay)
       (lookup +yandex)
       (lsp +eglot)
       (magit +forge)
       git-auto-commit
       (pass +auth)
       pdf
       nov
       emureader
       trashed
       tree-sitter
       tldr
       translate
       zox

       :os
       tty

       :lang
       emacs-lisp
       ;; common-lisp
       ;; (go +lsp +tree-sitter)
       (lua +lsp +tree-sitter +fennel)
       (python +lsp +tree-sitter +uv)
       ;; (scheme +guile)
       (sh +lsp +fish)
       (qt +lsp +tree-sitter)
       (web +lsp +tree-sitter)
       data
       (json +lsp +tree-sitter)
       (toml +lsp +tree-sitter)
       (yaml +lsp +tree-sitter)
       ;; (nix +lsp +tree-sitter)
       (pkgbuild +lsp)
       (org +roam +dragndrop +contacts)
       (markdown +tree-sitter +grip)
       (typst +lsp +tree-sitter +preview)
       (systemd +lsp)

       :email
       (mu4e +mbsync +org +gmail)

       :app
       calendar
       qutebrowser
       ;; ement
       ;; xmpp
       (telega +mnz +icons +sponsored2)
       osm
       (rss +org)
       srs
       pomm
       ;; mastodon
       ;; youtube

       :config
       compile-angel
       (default +bindings +smartparens +gnupg))
