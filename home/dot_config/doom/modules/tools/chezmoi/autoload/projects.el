;;; tools/chezmoi/autoload/projects.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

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
                 for root = (and (string-prefix-p "worktree " line)
                                 (expand-file-name (substring line 9)))
                 when (and root (file-directory-p root))
                 collect root)))))

;;;###autoload
(defun fr/chezmoi--command-directory (&optional preferred)
  "Return an existing directory for running chezmoi commands.
Use PREFERRED when it names an existing directory; otherwise prefer
the current worktree source directory, then the main source, then the
system temporary directory."
  (let ((dir (if (and (stringp preferred)
                      (file-directory-p preferred))
                 preferred
               (fr/chezmoi-source-dir))))
    (cond ((and (stringp dir) (file-directory-p dir)) dir)
          ((and (stringp fr/chezmoi-dir)
                (file-directory-p fr/chezmoi-dir))
           fr/chezmoi-dir)
          (t temporary-file-directory))))

;;;###autoload
(defun fr/chezmoi--command-buffer (name)
  "Return buffer NAME with a command directory as `default-directory'."
  (let* ((dir (fr/chezmoi--command-directory))
         (buffer (get-buffer-create name)))
    (with-current-buffer buffer
      (setq default-directory dir))
    buffer))

;;;###autoload
(defun fr/chezmoi--set-dispatch-directory (dir)
  "Set the persistent `*chezmoi*' buffer to run in DIR.
Return DIR."
  (when-let* ((buffer (get-buffer "*chezmoi*")))
    (with-current-buffer buffer
      (setq default-directory dir)))
  dir)

;;;###autoload
(defun fr/chezmoi--dispatch-in-directory (fn args)
  "Call FN with ARGS in the current worktree command directory."
  (let* ((dir (fr/chezmoi--command-directory))
         (default-directory dir))
    (fr/chezmoi--set-dispatch-directory dir)
    (funcall fn args)))

;;;###autoload
(defun fr/chezmoi--selected-worktree-root (&optional prompt)
  "Return the selected worktree root, or nil for the main source.
With PROMPT, prompt for a chezmoi worktree."
  (let ((current (fr/chezmoi--current-worktree-root)))
    (if prompt
        (let ((roots (or (fr/chezmoi--worktree-roots)
                         (and current (list current)))))
          (when roots
            (completing-read
             "Chezmoi worktree: " roots nil t nil nil
             (or current (fr/chezmoi--main-repo-dir) (car roots)))))
      current)))

;;;###autoload
(defun fr/chezmoi-source-dir (&optional prompt)
  "Return the source directory for the current chezmoi worktree.
Fall back to the main source when outside a worktree. With PROMPT,
prompt for a chezmoi worktree."
  (if-let* ((root (fr/chezmoi--selected-worktree-root prompt)))
      (fr/chezmoi--source-dir-in root)
    fr/chezmoi-dir))

;;;###autoload
(defun fr/chezmoi-private-config-dir (&optional prompt)
  "Return the source directory for Doom's private config.
Use the chezmoi worktree containing the current buffer, or the main
source worktree when the buffer is outside one. With PROMPT, prompt
for a chezmoi worktree."
  (file-name-as-directory
   (expand-file-name "dot_config/doom" (fr/chezmoi-source-dir prompt))))

;;;###autoload
(defun fr/chezmoi--read-file-absolute (prompt all-files &optional predicate hist mb-default)
  "Read an absolute file name from ALL-FILES."
  (require 'project)
  (funcall #'project--read-file-absolute
           prompt all-files predicate hist mb-default))

;;;###autoload
(defconst fr/chezmoi--target-prefixes
  '("after_" "before_" "create_" "dot_" "empty_" "encrypted_" "exact_"
    "executable_" "literal_" "modify_" "once_" "onchange_" "private_"
    "readonly_" "remove_" "run_" "symlink_")
  "Chezmoi source-state basename prefixes.")

;;;###autoload
(defconst fr/chezmoi--target-suffixes '(".literal" ".tmpl" ".asc")
  "Chezmoi source-state basename suffixes.")

;;;###autoload
(defun fr/chezmoi--target-basename (name)
  "Return the target basename for encoded source basename NAME, or nil."
  (let ((target name))
    (dolist (suffix fr/chezmoi--target-suffixes)
      (when (string-suffix-p suffix target)
        (setq target (substring target 0 (- (length target) (length suffix))))))
    (let ((dotted nil)
          (changed t))
      (while changed
        (setq changed nil)
        (catch 'matched
          (dolist (prefix fr/chezmoi--target-prefixes)
            (when (string-prefix-p prefix target)
              (setq target (substring target (length prefix)))
              (when (equal prefix "dot_")
                (setq dotted t))
              (setq changed t)
              (throw 'matched t)))))
      (when dotted
        (setq target (concat "." target))))
    (when (and (not (string-empty-p target))
               (not (equal target name)))
      target)))

;;;###autoload
(defun fr/chezmoi--target-major-mode (file)
  "Return the major mode derived from FILE's target basename, or nil."
  (when-let* ((target (fr/chezmoi--target-basename
                       (file-name-nondirectory file)))
              (mode (assoc-default target auto-mode-alist 'string-match)))
    (let ((final-mode
           (or (assoc-default mode
                              (bound-and-true-p treesit-major-mode-remap-alist))
               (assoc-default mode
                              (bound-and-true-p major-mode-remap-alist))
               (assoc-default mode
                              (bound-and-true-p major-mode-remap-defaults))
               mode)))
      (unless (and (listp final-mode) (null (car final-mode)))
        final-mode))))

;;;###autoload
(defun fr/chezmoi--template-source-p (file)
  "Return non-nil if FILE is a chezmoi template source file."
  (and file
       (fr/chezmoi--source-dir-for-file file)
       (or (string-suffix-p ".tmpl" file)
           (string-match-p "/\\.chezmoitemplates/" file))))

;;;###autoload
(defun fr/chezmoi--app-project-root (dir)
  "Return the per-app source project root for DIR, or nil."
  (when-let* ((dir (file-name-as-directory (expand-file-name dir)))
              (worktree (fr/chezmoi--worktree-root-for-dir dir))
              (source (fr/chezmoi--source-dir-in worktree)))
    (when (string-prefix-p source dir)
      (let* ((relative (file-relative-name
                        (directory-file-name dir)
                        (directory-file-name source)))
             (parts (split-string relative "/" t)))
        (when (and (equal (car parts) "dot_config")
                   (nth 1 parts))
          (file-name-as-directory
           (expand-file-name (concat "dot_config/" (nth 1 parts)) source)))))))

;;;###autoload
(defun fr/chezmoi-register-project-find ()
  "Register `fr/chezmoi-project-find` before projectile's finder."
  (add-hook 'project-find-functions #'fr/chezmoi-project-find -50))

;;;###autoload
(defun fr/chezmoi-project-find (dir)
  "Return a transient project for the source app directory containing DIR."
  (let* ((dir (file-name-as-directory (expand-file-name dir)))
         (root (fr/chezmoi--app-project-root dir))
         (buffer-file (and buffer-file-name
                           (expand-file-name buffer-file-name)))
         (buffer-dir (and buffer-file (file-name-directory buffer-file)))
         (fallback
          (and (not root)
               buffer-dir
               (equal (fr/chezmoi--worktree-root-for-dir dir)
                      (fr/chezmoi--worktree-root-for-dir buffer-dir))
               (fr/chezmoi--app-project-root buffer-dir))))
    (when-let* ((project-root (or root fallback)))
      (cons 'transient project-root))))

(defconst fr/doom-tangle-sources
  '(("config.org" . "config.el")
    ("overrides.org" . "config/fr-overrides.el"))
  "Org sources and default tangled outputs for the private Doom config.")

;;;###autoload
(defun fr/doom-tangle-config (&optional prompt)
  "Tangle Doom's private config sources in the current worktree.
Tangle `config.org' to `config.el' and to any explicit `:tangle'
targets it declares, such as `config/fr-*.el', and, when present,
tangle `overrides.org' to `config/fr-overrides.el'.  Return the tangled
files.  With prefix PROMPT, prompt for a chezmoi worktree."
  (interactive "P")
  (require 'org)
  (require 'ob-tangle)
  (let* ((dir (fr/chezmoi-private-config-dir prompt))
         (default-directory dir)
         (org-confirm-babel-evaluate nil)
         (org-babel-default-header-args
          (cons (cons :mkdirp "yes")
                (assq-delete-all :mkdirp org-babel-default-header-args)))
         (write-file-functions nil)
         (before-save-hook nil)
         (after-save-hook nil)
         (org-mode-hook nil)
         (org-startup-indented nil)
         (org-startup-folded nil)
         (vc-handled-backends nil)
         (org-inhibit-startup t)
         (tangled nil))
    (unless (file-exists-p (expand-file-name "config.org" dir))
      (user-error "No Doom config.org in %s" (abbreviate-file-name dir)))
    (dolist (pair fr/doom-tangle-sources)
      (let ((source (expand-file-name (car pair) dir))
            (dest (expand-file-name (cdr pair) dir)))
        (when (file-exists-p source)
          (if-let* ((files (org-babel-tangle-file source dest)))
              (progn
                (setq tangled (append tangled files))
                (message "Tangled %d file(s) from %s"
                         (length files) (abbreviate-file-name source)))
            (user-error "Failed to tangle %s" (abbreviate-file-name source))))))
    tangled))

;;;###autoload
(defun fr/chezmoi-browse-dotfiles ()
  "Browse the files in the current chezmoi source directory."
  (interactive)
  (let ((dir (fr/chezmoi-source-dir)))
    (unless (file-directory-p dir)
      (user-error "Chezmoi directory doesn't exist (%s)"
                  (abbreviate-file-name dir)))
    (doom-project-browse dir)))
