;;; config/fr-ghostel.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :term ghostel)
  (setopt ghostel-module-directory (fr/native-module-directory "ghostel")
          ghostel-module-auto-install 'download)

  (after! ghostel
    (setopt ghostel-query-before-killing nil) ; Disable confirm before killing ghostel
    ;; Keep the mode line visible; Doom hides it in terminal buffers.
    (remove-hook! 'ghostel-mode-hook #'mode-line-invisible-mode)

    (add-to-list 'ghostel-eval-cmds '("magit-status-setup-buffer" magit-status-setup-buffer))
    (add-to-list 'ghostel-eval-cmds '("magit-status" magit-status))

    (map! :map ghostel-mode-map
          :ni "C-\\" #'ghostel--send-event
          :ni "C-K" #'ghostel-previous-prompt
          :ni "C-j" #'ghostel-next-prompt
          :i "C-/" #'+ghostel/toggle))

  (defun fr/ghostel-run (program &optional args on-exit)
    "Run PROGRAM with ARGS in a new Ghostel buffer.
ON-EXIT is called with no arguments after the process exits, while
the terminal buffer is still current."
    (require 'ghostel)
    (let ((buffer (generate-new-buffer (format "*%s*" program)))
          (directory default-directory))
      (with-current-buffer buffer
        (setq default-directory directory))
      (switch-to-buffer buffer)
      (ghostel-exec buffer program args)
      (when (buffer-live-p buffer)
        (with-current-buffer buffer
          (when on-exit
            (add-hook 'ghostel-exit-functions
                      (lambda (_buffer _event) (funcall on-exit))
                      nil t)
            (unless (process-live-p ghostel--process)
              (funcall on-exit)))))
      buffer))

  (defun fr/ghostel-yazi ()
    "Open yazi in a Ghostel buffer and visit the chosen files."
    (interactive)
    (let* ((chooser (make-temp-file "yazi-chooser-"))
           (start (or buffer-file-name default-directory))
           (default-directory (if (file-directory-p start)
                                  start
                                (file-name-directory start))))
      (fr/ghostel-run
       "yazi" (list start (concat "--chooser-file=" chooser))
       (lambda ()
         (unwind-protect
             (when (file-exists-p chooser)
               (with-temp-buffer
                 (insert-file-contents chooser)
                 (dolist (destination (string-lines (buffer-string) t))
                   (find-file destination))))
           (ignore-errors (delete-file chooser)))))))

  (map! :leader
        (:prefix "f"
         :desc "Open directory in yazi" "m" #'fr/ghostel-yazi))

  (map! :desc "Toggle ghostel popup" :n "C-/" #'+ghostel/toggle))
