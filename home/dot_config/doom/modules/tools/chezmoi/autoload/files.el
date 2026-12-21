;;; tools/chezmoi/autoload/files.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/chezmoi--mode-overwrite-destination-h ()
  "Always sync the target on save when the destination option is set.
See `fr/chezmoi-mode-overwrite-destination'."
  (when (and chezmoi-mode
             fr/chezmoi-mode-overwrite-destination
             (fr/chezmoi--main-source-p (buffer-file-name)))
    (add-hook! 'after-save-hook :local #'chezmoi-write)))

;;;###autoload
(defun fr/chezmoi--target-file-in-source (source-file root)
  "Return the target file for SOURCE-FILE using worktree ROOT."
  (cl-first
   (chezmoi--dispatch
    (format "--source %s target-path %s"
            (shell-quote-argument root)
            (shell-quote-argument source-file)))))

;; Helper that collects every file under the chezmoi source directory,
;; used by `chezmoi-find' when invoked with a prefix argument.
;;;###autoload
(defun fr/chezmoi--all-files ()
  "Return all managed files plus hidden chezmoi config files from source directory."
  (let* ((managed (chezmoi-managed-files))
         (source-dir (fr/chezmoi-source-dir))
         (source-files
          (let ((default-directory source-dir))
            (cl-loop for entry in (file-expand-wildcards ".chezmoi*")
                     for abs = (expand-file-name entry)
                     if (file-regular-p abs)
                     collect (abbreviate-file-name abs)
                     else if (file-directory-p abs)
                     append (mapcar #'abbreviate-file-name
                                    (directory-files-recursively abs ".*" nil))))))
    (delete-dups (append managed source-files))))

;; Ported from the fork: upstream no longer provides this helper.
;;;###autoload
(defun fr/chezmoi--use-template (file)
  "Return non-nil if FILE matches `fr/chezmoi-use-template-source-mode-regex'."
  (cl-some (lambda (regex) (string-match-p regex file))
           fr/chezmoi-use-template-source-mode-regex))

;; Resolve a target path through the active worktree's source state.
;;;###autoload
(defun fr/chezmoi--source-file-for-find (file)
  "Return the source file for target FILE in the current worktree."
  (let ((source-dir (fr/chezmoi-source-dir)))
    (if (file-equal-p source-dir fr/chezmoi-dir)
        (chezmoi-source-file file)
      (when-let* ((root (fr/chezmoi--worktree-root-for-dir source-dir)))
        (cl-first
         (chezmoi--dispatch
          (format "--source %s source-path %s"
                  (shell-quote-argument root)
                  (shell-quote-argument file))))))))

;;;###autoload
(defun fr/chezmoi--show-buffer (buffer arg)
  "Display BUFFER as a popup, selecting it only with a prefix ARG."
  (display-buffer buffer)
  (when arg
    (when-let ((window (get-buffer-window buffer)))
      (select-window window))))

;; Ported from Lillenne's fork: helpers and merge commands that upstream
;; no longer ships.
;;;###autoload
(defun fr/chezmoi-source-file-p (file)
  "Return non-nil if FILE is in a chezmoi source directory."
  (and file (fr/chezmoi--source-dir-for-file file) t))

;;;###autoload
(defun fr/chezmoi--source-find-file-h ()
  "Enable `chezmoi-mode' and target mode for source files."
  (when (and buffer-file-name
             (fr/chezmoi-source-file-p buffer-file-name))
    (when-let* ((mode (fr/chezmoi--target-major-mode buffer-file-name)))
      (unless (eq major-mode mode)
        (funcall mode)))
    (unless chezmoi-mode
      (chezmoi-mode 1))))

;;;###autoload
(defun fr/chezmoi--template-inhibit-format-h ()
  "Skip formatting for chezmoi template source buffers."
  (fr/chezmoi--template-source-p buffer-file-name))

;;;###autoload
(defun fr/chezmoi--tangle-config-h ()
  "Tangle source Org config after saving it and update main targets."
  (when (and buffer-file-name
             (fr/chezmoi--private-config-p buffer-file-name)
             (member (file-name-nondirectory buffer-file-name)
                     '("config.org" "overrides.org")))
    (let ((files (fr/doom-tangle-config)))
      (when (fr/chezmoi--main-source-p buffer-file-name)
        (dolist (file files)
          (when (file-exists-p file)
            (chezmoi-write file)))))))

;;;###autoload
(defun fr/chezmoi-template-file-p (file)
  "Return non-nil if FILE is a chezmoi template file.
Does not check if the file is managed by chezmoi."
  (chezmoi--template-file-p (if (fr/chezmoi-source-file-p file)
                                file
                              (chezmoi-source-file file))))
