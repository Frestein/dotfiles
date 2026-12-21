;;; native-module.el --- Shared helpers for native modules  -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:
;; Helpers shared by config.org and local Doom modules that build native
;; modules locally.  Loaded from user-lisp before module config files.

;;; Code:

(declare-function doom-data-dir "doom-lib" (&rest paths))
(defvar doom-local-dir)

(defconst fr/native-module-root
  (file-name-as-directory (doom-data-dir "native-modules"))
  "Root directory for locally built native modules.")

(defun fr/native-module-directory (name)
  "Return the directory for native module NAME.
The returned path ends with a directory separator."
  (file-name-as-directory
   (expand-file-name name fr/native-module-root)))

(defun fr/native-module-source-directory (local-repo)
  "Return the straight source repository directory for LOCAL-REPO.
Avoid straight's own helpers, which may not be loaded in a fresh
session."
  (file-name-as-directory
   (expand-file-name (concat "straight/repos/" local-repo)
                     (or (bound-and-true-p straight-base-dir)
                         doom-local-dir))))

(defun fr/native-module-pkg-version (package)
  "Return the version of PACKAGE reported by pkg-config.
Return \"unknown\" if pkg-config is unavailable or the package is
not found."
  (let ((default-directory "/")
        (version (ignore-errors
                   (car (process-lines "pkg-config" "--modversion" package)))))
    (if (and version (not (string-empty-p version)))
        version
      "unknown")))

(defun fr/native-module-source-fingerprint (directory &optional entries)
  "Return a hash of source files in DIRECTORY.
If ENTRIES is non-nil, hash only the listed relative files or
directories.  File names and contents are hashed in sorted order."
  (let* ((directory (file-name-as-directory (expand-file-name directory)))
         (entries (or entries '(".")))
         (files
          (sort
           (delete-dups
            (apply #'append
                   (mapcar
                    (lambda (entry)
                      (let ((path (expand-file-name entry directory)))
                        (cond
                         ((file-regular-p path) (list path))
                         ((file-directory-p path)
                          (directory-files-recursively path ""))
                         (t nil))))
                    entries)))
           #'string<))
         (buffer (generate-new-buffer " *fr-native-module-fingerprint*")))
    (unwind-protect
        (with-current-buffer buffer
          (set-buffer-multibyte nil)
          (dolist (file files)
            (insert (file-relative-name file directory) "\0")
            (insert-file-contents-literally file)
            (insert "\0"))
          (secure-hash 'sha256 (current-buffer)))
      (kill-buffer buffer))))

(defun fr/native-module-stamp-file (directory)
  "Return the build stamp file path in DIRECTORY."
  (expand-file-name "build.stamp" directory))

(defun fr/native-module-read-stamp (directory)
  "Return the build stamp stored in DIRECTORY, or nil if missing."
  (let ((file (fr/native-module-stamp-file directory)))
    (when (file-readable-p file)
      (with-temp-buffer
        (insert-file-contents file)
        (buffer-string)))))

(defun fr/native-module-write-stamp (directory value)
  "Write build stamp VALUE into DIRECTORY atomically."
  (let* ((directory (file-name-as-directory (expand-file-name directory)))
         (file (fr/native-module-stamp-file directory)))
    (make-directory directory t)
    (let ((temp-file (make-temp-file
                      (expand-file-name "build.stamp." directory))))
      (unwind-protect
          (progn
            (write-region value nil temp-file nil 'silent)
            (rename-file temp-file file t))
        (when (file-exists-p temp-file)
          (delete-file temp-file))))))

(defun fr/native-module-stamp-matches-p (directory value)
  "Return non-nil if DIRECTORY's build stamp equals VALUE."
  (equal (fr/native-module-read-stamp directory) value))

(provide 'native-module)

;;; native-module.el ends here
