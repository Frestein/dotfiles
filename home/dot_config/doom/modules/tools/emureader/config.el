;;; tools/emureader/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(require 'native-module)

(use-package! emureader
  :hook (emureader-mode . (lambda () (hl-line-mode 0))))

(defvar fr/emureader--pending-stamp nil
  "Build stamp for the emureader module build in progress.")

(defun fr/emureader-stamp (&optional source-directory)
  "Return the expected build stamp for emureader.
SOURCE-DIRECTORY defaults to the straight package repository."
  (let ((source (or source-directory
                    (fr/native-module-source-directory "emureader"))))
    (format "mupdf=%s\nemacs=%s\nsource=%s\n"
            (fr/native-module-pkg-version "mupdf")
            emacs-version
            (fr/native-module-source-fingerprint
             source '("Makefile" "render")))))

(defun fr/emureader--stage-source (source directory)
  "Copy emureader build inputs from SOURCE into DIRECTORY."
  (make-directory directory t)
  (copy-file (expand-file-name "Makefile" source)
             (expand-file-name "Makefile" directory) t)
  (let ((render (expand-file-name "render" directory)))
    (when (file-exists-p render)
      (delete-directory render t))
    (copy-directory (expand-file-name "render" source)
                    render nil t t)))

(defun fr/emureader--building-p ()
  "Return non-nil if an emureader module compilation is running."
  (when-let* ((process (get-buffer-process
                        "*emureader-module-compilation*")))
    (process-live-p process)))

(defun fr/emureader-build-a (fn &rest args)
  "Stage emureader sources, then build the module using FN and ARGS."
  (let* ((directory (fr/native-module-directory "emureader"))
         (source (fr/native-module-source-directory "emureader")))
    (setq fr/emureader--pending-stamp nil)
    (condition-case err
        (progn
          (fr/emureader--stage-source source directory)
          ;; Upstream `emureader-build' deletes the module unconditionally.
          (unless (file-exists-p emureader-module)
            (write-region "" nil emureader-module nil 'silent))
          (setq fr/emureader--pending-stamp (fr/emureader-stamp directory))
          (save-window-excursion
            (apply fn args)))
      (error
       (setq fr/emureader--pending-stamp nil)
       (signal (car err) (cdr err))))))

(defun fr/emureader--post-build-a (fn compilation-buffer status)
  "Run FN, recording the build stamp on build completion."
  (let ((stamp fr/emureader--pending-stamp)
        (directory (fr/native-module-directory "emureader")))
    (setq fr/emureader--pending-stamp nil)
    (if (not (string-prefix-p "finished" status))
        (funcall fn compilation-buffer status)
      (when stamp
        (fr/native-module-write-stamp directory stamp))
      (if (and stamp (featurep 'emureader-dyn))
          ;; The module already loaded in this Emacs process cannot be
          ;; replaced safely, so leave the running session untouched.
          (message "Emureader: module rebuilt; restart Emacs to load it")
        (condition-case err
            (funcall fn compilation-buffer status)
          (error
           (when stamp
             (let ((stamp-file (fr/native-module-stamp-file directory)))
               (when (file-exists-p stamp-file)
                 (delete-file stamp-file))))
           (signal (car err) (cdr err))))))))

(defun fr/emureader-module-stale-p ()
  "Return non-nil if emureader's module is missing or stale."
  (not (and (file-exists-p emureader-module)
            (fr/native-module-stamp-matches-p
             (fr/native-module-directory "emureader")
             (fr/emureader-stamp)))))

(defun fr/emureader-module-available-p ()
  "Return non-nil if emureader's native module is loaded.
Load a current module from disk if it has not been loaded yet."
  (or (featurep 'emureader-dyn)
      (when (not (fr/emureader-module-stale-p))
        (condition-case nil
            (progn
              (emureader--load-module)
              (featurep 'emureader-dyn))
          (error nil)))))

(defun fr/emureader-ensure-module ()
  "Ensure emureader's native module is current.
Start an asynchronous rebuild if the module is missing or stale."
  (unless (and (fr/emureader-module-available-p)
               (not (fr/emureader-module-stale-p)))
    (unless (fr/emureader--building-p)
      (condition-case err
          (emureader-build)
        (error
         (message "emureader: failed to start module build: %s"
                  (error-message-string err)))))))

(when (modulep! :tools emureader)
  (after! emureader
    (setq emureader-directory (fr/native-module-directory "emureader")
          emureader-module (expand-file-name
                            (concat "emureader-dyn" module-file-suffix)
                            emureader-directory))
    (advice-add 'emureader-build :around #'fr/emureader-build-a)
    (advice-add 'emureader--post-build :around
                #'fr/emureader--post-build-a)
    (advice-add 'emureader-module-available-p :override
                #'fr/emureader-module-available-p)
    (advice-add 'emureader-ensure-module :override
                #'fr/emureader-ensure-module)))
