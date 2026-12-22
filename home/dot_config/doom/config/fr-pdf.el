;;; config/fr-pdf.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(defvar fr/pdf-tools--building nil
  "Non-nil while an epdfinfo build is in progress.")

(defun fr/pdf-tools-stamp (&optional source-directory)
  "Return the expected build stamp for PDF Tools' epdfinfo server.
SOURCE-DIRECTORY defaults to the straight package repository."
  (let ((source (or source-directory
                    (fr/native-module-source-directory "pdf-tools"))))
    (format "poppler=%s\npoppler-glib=%s\nemacs=%s\nsource=%s\n"
            (fr/native-module-pkg-version "poppler")
            (fr/native-module-pkg-version "poppler-glib")
            emacs-version
            (fr/native-module-source-fingerprint source '("server")))))

(defun fr/pdf-tools--stage-source (source directory)
  "Copy PDF Tools server sources from SOURCE into DIRECTORY."
  (let ((server (expand-file-name "server" directory)))
    (make-directory directory t)
    (when (file-exists-p server)
      (delete-directory server t))
    (copy-directory (expand-file-name "server" source)
                    server nil t t)))

(defun fr/pdf-tools-ready-p ()
  "Return non-nil if epdfinfo is current and usable."
  (and (file-executable-p pdf-info-epdfinfo-program)
       (fr/native-module-stamp-matches-p
        (fr/native-module-directory "pdf-tools")
        (fr/pdf-tools-stamp))
       (or (pdf-info-running-p)
           (ignore-errors (pdf-info-check-epdfinfo) t))))

(defun fr/pdf-tools--build-finished (executable stamp)
  "Handle finished epdfinfo build with EXECUTABLE and expected STAMP."
  (setq fr/pdf-tools--building nil)
  (if (not executable)
      (message "PDF Tools: epdfinfo build failed; see compilation buffer")
    (condition-case err
        (progn
          (when (pdf-info-running-p)
            (pdf-info-quit))
          (setopt pdf-info-epdfinfo-program executable)
          (fr/native-module-write-stamp
           (fr/native-module-directory "pdf-tools")
           stamp)
          (let ((pdf-info-restart-process-p t))
            (pdf-info-process-assert-running)
            (pdf-tools-install-noverify))
          (message "PDF Tools: epdfinfo built successfully"))
      (error
       (message "PDF Tools: failed to activate rebuilt epdfinfo: %s"
                (error-message-string err))))))

(defun fr/pdf-tools-ensure-server ()
  "Start an asynchronous epdfinfo build if one is not already running.
Return non-nil if a build is running or the server is ready."
  (cond
   (fr/pdf-tools--building t)
   ((fr/pdf-tools-ready-p) t)
   (t
    (condition-case err
        (let* ((directory (fr/native-module-directory "pdf-tools"))
               (source (fr/native-module-source-directory "pdf-tools"))
               (build-directory (expand-file-name "server" directory)))
          (fr/pdf-tools--stage-source source directory)
          (let ((stamp (fr/pdf-tools-stamp directory)))
            (setq fr/pdf-tools--building t)
            (save-window-excursion
              (pdf-tools-build-server
               directory t nil
               (lambda (executable)
                 (fr/pdf-tools--build-finished executable stamp))
               build-directory)))
          t)
      (error
       (setq fr/pdf-tools--building nil)
       (message "PDF Tools: failed to start epdfinfo build: %s"
                (error-message-string err))
       nil)))))

(defun fr/pdf-tools--pdf-view-mode-a (fn &rest args)
  "Enable `pdf-view-mode' only when epdfinfo is ready.
Otherwise start an asynchronous build and leave the buffer in
`fundamental-mode' until the build finishes."
  (if (fr/pdf-tools-ready-p)
      (apply fn args)
    (fundamental-mode)
    (when (fr/pdf-tools-ensure-server)
      (message "PDF Tools: building epdfinfo server; the PDF will reopen when ready"))))

(when (modulep! :tools pdf)
  (after! pdf-view
    (setopt pdf-info-epdfinfo-program
            (expand-file-name "epdfinfo"
                              (fr/native-module-directory "pdf-tools")))
    (advice-add 'pdf-view-mode :around
                #'fr/pdf-tools--pdf-view-mode-a))

  (after! pdf-tools
    (advice-remove 'pdf-view-mode #'+pdf--install-epdfinfo-a))

  ;; FIX: pdf-view-roll-minor-mode has been broken in Emacs 31
  ;; (add-hook 'pdf-view-mode-hook #'pdf-view-roll-minor-mode)
  (add-hook 'pdf-view-mode-hook #'(lambda () (hl-line-mode 0)))

  (map! :map pdf-view-mode-map
        :n "K" #'pdf-roll-previous-page
        :n "J" #'pdf-roll-next-page
        :n "S-<wheel-up>" #'pdf-roll-previous-page
        :n "S-<wheel-down>" #'pdf-roll-next-page
        :n "gp" #'pdf-view-goto-page))

(when (modulep! :tools pdf)
  (use-package! pdf-misc
    :after pdf-view
    :bind (:map pdf-view-mode-map
                ([remap pdf-misc-print-document] . 'fr/pdf-misc-print-pages))
    :config
    (setopt pdf-misc-print-program-executable (executable-find "lp"))

    (defun fr/pdf-misc-print-pages (filename pages &optional interactive-p)
      "Wrapper for `pdf-misc-print-document' to add page selection support"
      (interactive (list (pdf-view-buffer-file-name)
                         (read-string "Page range (empty for all pages): "
                                      (number-to-string (pdf-view-current-page)))
                         t)
                   pdf-view-mode)
      (let ((pdf-misc-print-program-args
             (if (not (string-blank-p pages))
                 (cons (concat "-P " pages) pdf-misc-print-program-args)
               pdf-misc-print-program-args)))
        (pdf-misc-print-document filename)))))
