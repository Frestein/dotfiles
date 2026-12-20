;;; tools/chezmoi/autoload/projects.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/chezmoi--main-repo-dir ()
  "Return the main chezmoi git repository root, or nil."
  (when (file-directory-p fr/chezmoi-dir)
    (let ((default-directory fr/chezmoi-dir))
      (ignore-errors
        (expand-file-name
         (car (process-lines "git" "rev-parse" "--show-toplevel")))))))

;;;###autoload
(defun fr/chezmoi--source-dir-in (repo)
  "Return the chezmoi source directory inside worktree REPO."
  (let* ((repo (file-name-as-directory (expand-file-name repo)))
         (root-file (expand-file-name ".chezmoiroot" repo))
         (relative
          (if (file-readable-p root-file)
              (with-temp-buffer
                (insert-file-contents root-file)
                (string-trim (buffer-string)))
            "")))
    (file-name-as-directory (expand-file-name relative repo))))

;;;###autoload
(defun fr/chezmoi--worktree-root-for-file (file)
  "Return the chezmoi worktree root containing FILE, or nil."
  (when file
    (fr/chezmoi--worktree-root-for-dir
     (file-name-directory (expand-file-name file)))))

;;;###autoload
(defun fr/chezmoi--source-dir-for-file (file)
  "Return the chezmoi source directory containing FILE, or nil."
  (when-let* ((file (expand-file-name file))
              (worktree (fr/chezmoi--worktree-root-for-file file))
              (source (fr/chezmoi--source-dir-in worktree)))
    (when (string-prefix-p source file)
      source)))

;;;###autoload
(defun fr/chezmoi--main-source-p (&optional file)
  "Return non-nil if FILE is in the main chezmoi source directory."
  (when-let* ((file (or file buffer-file-name))
              (source (fr/chezmoi--source-dir-for-file file)))
    (and (file-directory-p fr/chezmoi-dir)
         (file-equal-p source fr/chezmoi-dir))))

;;;###autoload
(defun fr/chezmoi--linked-source-p (&optional file)
  "Return non-nil if FILE is in a linked chezmoi worktree source tree."
  (let ((file (or file buffer-file-name)))
    (and (fr/chezmoi--source-dir-for-file file)
         (not (fr/chezmoi--main-source-p file)))))

;;;###autoload
(defun fr/chezmoi--private-config-p (file)
  "Return non-nil if FILE is in a source Doom private config directory."
  (when-let* ((file (expand-file-name file))
              (source (fr/chezmoi--source-dir-for-file file)))
    (string-prefix-p (expand-file-name "dot_config/doom/" source) file)))

;;;###autoload
(defun fr/chezmoi--private-config-dir-in (repo)
  "Return the source Doom private config directory in REPO."
  (file-name-as-directory
   (expand-file-name "dot_config/doom" (fr/chezmoi--source-dir-in repo))))

;;;###autoload
(defun fr/chezmoi--worktree-root-for-dir (dir)
  "Return the chezmoi worktree root containing DIR, or nil."
  (when (and dir (file-directory-p dir))
    (ignore-errors
      (let ((root
             (expand-file-name
              (car (process-lines "git" "-C" dir "rev-parse"
                                  "--show-toplevel")))))
        (when (file-directory-p (fr/chezmoi--private-config-dir-in root))
          root)))))

;;;###autoload
(defun fr/chezmoi--current-worktree-root ()
  "Return the chezmoi worktree root containing the current buffer, or nil."
  (let ((dir (or (and buffer-file-name
                      (file-name-directory buffer-file-name))
                 default-directory)))
    (fr/chezmoi--worktree-root-for-dir dir)))

;;;###autoload
(defun fr/chezmoi--worktree-roots ()
  "Return all worktree roots for the main chezmoi repository."
  (when-let* ((main (fr/chezmoi--main-repo-dir)))
    (let ((default-directory main))
      (ignore-errors
        (cl-loop for line in (process-lines "git" "worktree" "list"
                                            "--porcelain")
                 when (string-prefix-p "worktree " line)
                 collect (expand-file-name (substring line 9)))))))

;;;###autoload
(defun fr/chezmoi-private-config-dir (&optional prompt)
  "Return the source directory for Doom's private config.
Use the chezmoi worktree containing the current buffer, or the main
source worktree when the buffer is outside one. With PROMPT, prompt
for a chezmoi worktree."
  (let* ((current (fr/chezmoi--current-worktree-root))
         (root
          (if prompt
              (let ((roots (or (fr/chezmoi--worktree-roots)
                               (and current (list current)))))
                (when roots
                  (completing-read
                   "Chezmoi worktree: " roots nil t nil nil
                   (or current (fr/chezmoi--main-repo-dir) (car roots)))))
            current)))
    (if root
        (fr/chezmoi--private-config-dir-in root)
      (file-name-as-directory
       (expand-file-name "dot_config/doom" fr/chezmoi-dir)))))

;;;###autoload
(defun fr/chezmoi--read-file-absolute (prompt all-files &optional predicate hist mb-default)
  "Read an absolute file name from ALL-FILES."
  (require 'project)
  (funcall #'project--read-file-absolute
           prompt all-files predicate hist mb-default))

;;;###autoload
(defun fr/doom-tangle-config (&optional prompt)
  "Tangle Doom's private config.org to config.el in the current worktree.
With prefix PROMPT, prompt for a chezmoi worktree."
  (interactive "P")
  (require 'org)
  (require 'ob-tangle)
  (let* ((dir (fr/chezmoi-private-config-dir prompt))
         (source (expand-file-name "config.org" dir))
         (dest (expand-file-name "config.el" dir))
         (default-directory dir))
    (unless (file-exists-p source)
      (user-error "No Doom config.org in %s" (abbreviate-file-name dir)))
    (let ((org-confirm-babel-evaluate nil)
          (write-file-functions nil)
          (before-save-hook nil)
          (after-save-hook nil)
          (org-mode-hook nil)
          (org-startup-indented nil)
          (org-startup-folded nil)
          (vc-handled-backends nil)
          (org-inhibit-startup t))
      (if-let* ((files (org-babel-tangle-file source dest)))
          (message "Tangled %d file(s) to %s"
                   (length files) (abbreviate-file-name dest))
        (user-error "Failed to tangle %s" (abbreviate-file-name source))))))

;;;###autoload
(defun fr/chezmoi-dominating-file (names &optional dir)
  "Return the nearest of NAMES above DIR within `fr/chezmoi-dir'.

Searches upward from DIR (or `default-directory'), trying each
name at every level, and returns its absolute path, or nil if DIR
lies outside the chezmoi source directory or nothing was found."
  (catch 'found
    (setq dir (file-name-as-directory
               (expand-file-name (or dir default-directory))))
    (while (string-prefix-p fr/chezmoi-dir dir)
      (dolist (name names)
        (let ((candidate (expand-file-name name dir)))
          (when (file-exists-p candidate)
            (throw 'found candidate))))
      (setq dir (file-name-directory (directory-file-name dir))))))

;;;###autoload
(defun fr/chezmoi-browse-dotfiles ()
  "Browse the files in `fr/chezmoi-dir' using `doom-project-browse'."
  (interactive)
  (unless (file-directory-p fr/chezmoi-dir)
    (user-error "Chezmoi directory doesn't exist (%s)" (abbreviate-file-name fr/chezmoi-dir)))
  (doom-project-browse fr/chezmoi-dir))

;; TODO: Dubious shit. I don't remember what I wanted from this function.
;;;###autoload
(defun fr/chezmoi-projectile-find-file ()
  "TODO
Browse the files in `fr/chezmoi-dir' using `projectile-find-file'."
  (interactive)
  (projectile-switch-project-by-name fr/chezmoi-dir)
  (call-interactively #'projectile-find-file))
