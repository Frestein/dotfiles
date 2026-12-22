;;; config/fr-files.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :emacs tramp)
  ;; GNU coreutils `readlink' quotes its output when stdout is a TTY.
  ;; TRAMP reads the output through a PTY, so `file-truename' returns
  ;; a shell-quoted name like "'/path with spaces'".  Dired then treats
  ;; the quotes as part of the directory name and fails.  Piping through
  ;; `cat' makes stdout a pipe, so `readlink' prints the raw name.
  (after! tramp-sh
    (setq tramp-readlink-file-truename
          "if %m -h \"$1\"; then echo t; else echo nil; fi\n%r \"$1\" | cat"))

  (when (modulep! :tools lsp +eglot)
    (after! eglot
      (defadvice! fr/eglot--skip-remote-a (fn &rest args)
        "Call FN with ARGS only in non-remote buffers."
        :around #'eglot-ensure
        (unless (file-remote-p default-directory)
          (apply fn args)))))

  ;; Format remote buffers with formatters installed on the remote host.
  ;; TRAMP makes these formatter runs synchronous.
  (when (modulep! :editor format)
    (after! apheleia
      (setopt apheleia-remote-algorithm 'remote))))

(setopt image-auto-resize 'fit-window)
(setopt image-use-external-converter t)

(add-to-list 'auto-mode-alist '("\\.hei[cf]\\'" . image-mode))

(defun fr/image-random ()
  "Open a random image file from the current directory."
  (interactive)
  (let* ((dir default-directory)
         (files (directory-files dir t
                                 "\\.\\(jpg\\|jpeg\\|png\\|gif\\|bmp\\|svg\\|heic\\|heif\\)$" t))
         (file (nth (random (length files)) files)))
    (if file (find-file file) (message "No images in %s" dir))))

(map! :map image-mode-map
      :n "n" #'image-next-file
      :n "p" #'image-previous-file
      :n "c" #'image-crop
      :n "r" #'image-rotate
      :n "R" #'fr/image-random)

(setopt speedbar-prefer-window t)
