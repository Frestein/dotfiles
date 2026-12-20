;;; config/compile-angel/init.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Ensure Emacs loads the most recent byte-compiled files.
(setopt load-prefer-newer t)

;; Ensure that quitting only occurs once Emacs finishes native compiling,
;; preventing incomplete or leftover compilation files in `/tmp`.
(setopt native-comp-async-query-on-exit t)

;; Non-nil means to native compile packages as part of their installation.
(setopt package-native-compile t)

(use-package! compile-angel
  :hook (doom-after-modules-config . compile-angel-on-load-mode)
  :config
  (push "/init.el" compile-angel-excluded-path-suffixes)
  (push "/early-init.el" compile-angel-excluded-path-suffixes)
  (compile-angel-exclude-directory doom-emacs-dir))
