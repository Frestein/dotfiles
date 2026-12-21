;;; tools/chezmoi/autoload/merge.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defvar lil/chezmoi--merge-procs nil
  "List of active chezmoi merge processes.")

;;;###autoload
(defun lil/chezmoi-merge (file)
  "Run `chezmoi merge' on FILE.
Requires chezmoi to be configured with an external mergetool."
  (interactive
   (list (chezmoi--completing-read "Select a dotfile to merge: "
                                   (chezmoi-changed-files)
                                   'project-file)))
  (when (file-exists-p file)
    (push (start-process-shell-command
           "chezmoi" nil
           (format "%s merge %s"
                   chezmoi-command (shell-quote-argument file)))
          lil/chezmoi--merge-procs)))

;;;###autoload
(defun lil/chezmoi-merge-all ()
  "Run `chezmoi merge-all'."
  (interactive)
  (push (start-process-shell-command
         "chezmoi" nil (format "%s merge-all" chezmoi-command))
        lil/chezmoi--merge-procs))

;;;###autoload
(defun lil/chezmoi-merge-quit ()
  "Kill all chezmoi merge processes started by `lil/chezmoi-merge'."
  (interactive)
  (dolist (process lil/chezmoi--merge-procs)
    (kill-process process))
  (setq lil/chezmoi--merge-procs nil))

;;;###autoload
(defun lil/chezmoi--get-ancestor (source-file)
  "Return the ancestor of SOURCE-FILE from git HEAD as a temporary file."
  (let* ((root (or (fr/chezmoi--worktree-root-for-file source-file)
                   fr/chezmoi-dir))
         (relative (file-relative-name source-file root))
         (rev (string-trim
               (shell-command-to-string
                (format "git -C %s rev-parse --short HEAD"
                        (shell-quote-argument root)))))
         (temp-name (expand-file-name relative
                                      (expand-file-name rev temporary-file-directory))))
    (make-directory (file-name-directory temp-name) t)
    (with-temp-file temp-name
      (insert (shell-command-to-string
               (format "git -C %s show %s"
                       (shell-quote-argument root)
                       (shell-quote-argument (concat rev ":" relative))))))
    temp-name))

;;;###autoload
(defun lil/chezmoi-template--buffer (template-file)
  "Execute TEMPLATE-FILE and return a buffer with the result."
  (unless (fr/chezmoi-template-file-p template-file)
    (error "File: %s is not a chezmoi template file" template-file))
  (let ((buf (get-buffer-create (generate-new-buffer-name template-file))))
    (with-current-buffer buf
      (insert (chezmoi-template-execute
               (with-temp-buffer
                 (insert-file-contents template-file)
                 (buffer-string)))))
    buf))

;;;###autoload
(defun lil/chezmoi-ediff-merge (file)
  "Start an `ediff-merge-with-ancestor' session of FILE.
Merge source, target and ancestor.  Does not run `chezmoi merge'."
  (interactive (list (buffer-file-name)))
  (require 'ediff)
  (let* ((target (chezmoi-target-file-p file))
         (source-file (if target (chezmoi-source-file file) file))
         (target-file (if target file (chezmoi-target-file file))))
    (unless (and source-file target-file)
      (user-error "Could not find source and target files for %s" file))
    (ediff-merge-buffers-with-ancestor
     (if (fr/chezmoi-template-file-p source-file)
         (lil/chezmoi-template--buffer source-file)
       (find-file source-file))
     (find-file-noselect target-file)
     (find-file-noselect (lil/chezmoi--get-ancestor source-file)))))
