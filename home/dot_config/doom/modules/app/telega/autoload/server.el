;;; app/telega/autoload/server.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(require 'native-module)

;;;###autoload
(defun fr/telega-stamp (&optional source-directory)
  "Return the expected build stamp for telega's native server.
SOURCE-DIRECTORY defaults to the straight package repository."
  (let ((source (or source-directory
                    (fr/native-module-source-directory "telega.el"))))
    (format "tdjson=%s\nemacs=%s\ntelega=%s\nserver-min=%s\nsource=%s\n"
            (fr/native-module-pkg-version "tdjson")
            emacs-version
            telega-version
            telega-server-min-version
            (fr/native-module-source-fingerprint
             source '("Makefile" "server")))))

;;;###autoload
(defun fr/telega--stage-source (source directory)
  "Copy telega server build inputs from SOURCE into DIRECTORY."
  (make-directory directory t)
  (copy-file (expand-file-name "Makefile" source)
             (expand-file-name "Makefile" directory) t)
  (let ((server (expand-file-name "server" directory)))
    (when (file-exists-p server)
      (delete-directory server t))
    (copy-directory (expand-file-name "server" source)
                    server nil t t)))

;;;###autoload
(defun fr/telega-server-usable-p ()
  "Return non-nil if telega-server is current and can run."
  (let* ((directory (fr/native-module-directory "telega"))
         (program (expand-file-name telega-server-command
                                    telega-directory)))
    (and (fr/native-module-stamp-matches-p directory (fr/telega-stamp))
         (file-executable-p program)
         (let ((default-directory "/"))
           (ignore-errors
             (zerop (call-process program nil nil nil "-h")))))))

;;;###autoload
(defun fr/telega-rebuild-server ()
  "Stage and synchronously rebuild telega-server."
  (let* ((directory (fr/native-module-directory "telega"))
         (source (fr/native-module-source-directory "telega.el")))
    (fr/telega--stage-source source directory)
    (let ((stamp (fr/telega-stamp directory)))
      (save-window-excursion
        (let ((telega--lib-directory directory))
          (telega-server-build "")))
      (fr/native-module-write-stamp directory stamp))))

;;;###autoload
(defun fr/telega-server-ensure-build-a (fn &rest args)
  "Ensure telega-server is current, rebuilding if needed.
Defer to FN with ARGS when using a dockerized telega-server."
  (if telega-use-docker
      (apply fn args)
    (unless (fr/telega-server-usable-p)
      (fr/telega-rebuild-server))
    (let ((default-directory "/")
          (exec-path (cons telega-directory exec-path)))
      (or (executable-find telega-server-command)
          (error "`%s' not found in exec-path" telega-server-command)))))
