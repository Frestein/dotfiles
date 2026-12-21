;;; tools/chezmoi/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defcustom fr/chezmoi-dir (file-name-as-directory
                           (string-trim-right (shell-command-to-string "chezmoi source-path")))
  "Location of the chezmoi directory."
  :type '(string)
  :group 'chezmoi)

(defcustom fr/chezmoi-doom-private-dir (concat fr/chezmoi-dir "/dot_config/doom/")
  "Location of the chezmoi managed doom private directory."
  :type '(string)
  :group 'chezmoi
  :set-after '(fr/chezmoi-dir))

(setopt fr/chezmoi-dir
        (if-let* ((dir (getenv "CHEZMOIROOT")))
            (file-name-as-directory dir)
          (file-name-as-directory
           (string-trim-right (shell-command-to-string "chezmoi source-path")))))

(defadvice! fr/doom-find-file-in-private-config-a (arg)
  "Search for a file in the source Doom private config.
With prefix ARG, prompt for a chezmoi worktree."
  :override #'doom/find-file-in-private-config
  (interactive "P")
  (let ((dir (fr/chezmoi-private-config-dir arg))
        (project-read-file-name-function #'fr/chezmoi--read-file-absolute))
    (unless (file-directory-p dir)
      (user-error "Doom private config source directory doesn't exist (%s)"
                  (abbreviate-file-name dir)))
    (doom-project-find-file dir)))

(defadvice! fr/doom-open-private-config-a (arg)
  "Browse the source Doom private config.
With prefix ARG, prompt for a chezmoi worktree."
  :override #'doom/open-private-config
  (interactive "P")
  (let ((dir (fr/chezmoi-private-config-dir arg)))
    (unless (file-directory-p dir)
      (user-error "Doom private config source directory doesn't exist (%s)"
                  (abbreviate-file-name dir)))
    (doom-project-browse dir)))

(use-package! chezmoi
  :config
  ;; `lil/' marks code ported from Lillenne's fork and absent upstream; `fr/'
  ;; is our own glue. Drop the prefix when preparing an upstream patch.
  ;; Upstream dropped these knobs.
  (defcustom fr/chezmoi-mode-overwrite-destination nil
    "Always attach a hook to write to the target file in chezmoi buffers.
If the target has been changed, it will be overwritten."
    :group 'chezmoi
    :type '(boolean))

  (defcustom fr/chezmoi-use-template-source-mode-regex '(".*")
    "If any regex matches, activate the target file major mode in template files."
    :group 'chezmoi
    :type '(repeat string))

  (setopt fr/chezmoi-mode-overwrite-destination t)

  (defun fr/chezmoi--mode-overwrite-destination-h ()
    "Always sync the target on save when the destination option is set.
See `fr/chezmoi-mode-overwrite-destination'."
    (when (and chezmoi-mode
               fr/chezmoi-mode-overwrite-destination
               (fr/chezmoi--main-source-p (buffer-file-name)))
      (add-hook! 'after-save-hook :local #'chezmoi-write)))

  (defadvice! fr/chezmoi-mode-a (fn &optional arg)
    "Keep automatic target sync enabled only for main source buffers."
    :around #'chezmoi-mode
    (funcall fn arg)
    (when (and chezmoi-mode
               (not (fr/chezmoi--main-source-p (buffer-file-name))))
      (remove-hook 'after-save-hook #'chezmoi-write t)))

  (defun fr/chezmoi--target-file-in-source (source-file root)
    "Return the target file for SOURCE-FILE using worktree ROOT."
    (cl-first
     (chezmoi--dispatch
      (format "--source %s target-path %s"
              (shell-quote-argument root)
              (shell-quote-argument source-file)))))

  (defadvice! fr/chezmoi-write-a (fn &optional file arg)
    "Sync FILE using the source worktree that contains it.
For a linked worktree, apply its target with that worktree as the source
state.  Otherwise delegate to FN."
    :around #'chezmoi-write
    (let* ((file (or file (buffer-file-name)))
           (root (and file (fr/chezmoi--worktree-root-for-file file))))
      (if (and file root (fr/chezmoi--linked-source-p file))
          (let* ((target-file (fr/chezmoi--target-file-in-source file root))
                 (cmd (format "--source %s apply %s%s"
                              (shell-quote-argument root)
                              (if target-file
                                  (shell-quote-argument target-file)
                                "")
                              (if arg " --force" ""))))
            (if (and target-file (chezmoi--dispatch cmd))
                (progn
                  (message "Wrote target: %s" target-file)
                  target-file)
              (message "Failed to write %s. Use chezmoi-write with prefix arg to resolve with chezmoi."
                       target-file)
              nil))
        (funcall fn file arg))))

  ;; `chezmoi managed' includes `.chezmoiscripts', which breaks `chezmoi-find';
  ;; drop `.chezmoi*' entries.
  (defadvice! fr/chezmoi-managed ()
    "List all files and directories managed by chezmoi."
    :override #'chezmoi-managed
    (thread-last "managed"
                 chezmoi--dispatch
                 (cl-remove-if (lambda (file) (string-prefix-p ".chezmoi" file)))
                 (cl-map 'list (lambda (file) (concat "~/" file)))))

  ;; Helper that collects every file under the chezmoi source directory,
  ;; used by `chezmoi-find' when invoked with a prefix argument.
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
  (defun fr/chezmoi--use-template (file)
    "Return non-nil if FILE matches `fr/chezmoi-use-template-source-mode-regex'."
    (cl-some (lambda (regex) (string-match-p regex file))
             fr/chezmoi-use-template-source-mode-regex))

  ;; Resolve a target path through the active worktree's source state.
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

  (defadvice! fr/chezmoi-find (file)
    "Edit a source FILE managed by chezmoi.

If the target file has the same state as the source file, add a hook to
`save-buffer' that applies the source state to the target state.  This way, when
the buffer editing the source state is saved the target state is kept in sync.
Note: Does not run =chezmoi edit=.

With a prefix argument (\\[universal-argument]), include hidden chezmoi
configuration files."
    :override 'chezmoi-find
    (interactive
     (list
      (let ((files (if current-prefix-arg
                       (fr/chezmoi--all-files)
                     (chezmoi-managed-files))))
        (chezmoi--completing-read "Select a dotfile to edit: "
                                  files
                                  'project-file))))
    (if (fr/chezmoi-source-file-p file)
        (find-file file)
      (let ((source-file (fr/chezmoi--source-file-for-find file)))
        (when source-file
          (find-file source-file)
          (let ((target-file (expand-file-name file)))
            (when-let ((mode (and (fr/chezmoi--use-template target-file)
                                  (assoc-default target-file auto-mode-alist 'string-match))))
              (let ((final-mode (or (assoc-default mode treesit-major-mode-remap-alist)
                                    (assoc-default mode major-mode-remap-alist)
                                    (assoc-default mode major-mode-remap-defaults)
                                    mode)))
                (funcall
                 (if (and (listp final-mode) (null (car final-mode)))
                     (save-window-excursion
                       (let* ((existed (get-file-buffer target-file))
                              (_ (find-file target-file))
                              (m major-mode))
                         (unless existed (kill-current-buffer))
                         m))
                   final-mode))))
            (message target-file)
            (unless chezmoi-mode (chezmoi-mode))
            source-file)))))

  (defun fr/chezmoi--show-buffer (buffer arg)
    "Display BUFFER as a popup, selecting it only with a prefix ARG."
    (display-buffer buffer)
    (when arg
      (when-let ((window (get-buffer-window buffer)))
        (select-window window))))

  (defun fr/chezmoi-status (arg)
    "View output of `chezmoi status' in a status-buffer.
If ARG is non-nil, switch to the status-buffer."
    (interactive "i")
    (let ((b (get-buffer-create "*chezmoi-status*")))
      (with-current-buffer b
        (let ((inhibit-read-only t))
          (erase-buffer)
          (insert
           (chezmoi--locally
            (chezmoi--command-result-output
             (chezmoi--run-command
              (chezmoi--command-line "--no-pager status --use-builtin-diff")))))
          (diff-mode)
          (read-only-mode 1)
          (whitespace-mode 0)))
      (fr/chezmoi--show-buffer b arg)
      b))

  ;; Upstream's version uses `switch-to-buffer' (which ignores popup rules) and
  ;; lets the configured delta pager emit ANSI codes, so override both.
  (defadvice! fr/chezmoi-diff (arg)
    "View output of `chezmoi diff' in a diff-buffer.
If ARG is non-nil, switch to the diff-buffer."
    :override #'chezmoi-diff
    (interactive "i")
    (let ((b (get-buffer-create "*chezmoi-diff*")))
      (with-current-buffer b
        (let ((inhibit-read-only t))
          (erase-buffer)
          (insert
           (chezmoi--locally
            (chezmoi--command-result-output
             (chezmoi--run-command
              (chezmoi--command-line "--no-pager diff --use-builtin-diff")))))
          (diff-mode)
          (read-only-mode 1)
          (whitespace-mode 0)))
      (fr/chezmoi--show-buffer b arg)
      b))

  ;; The original function does not support the --encrypt flag.
  (defadvice! fr/chezmoi-dired-add-marked-files (&optional arg)
    "Add files marked in Dired to source state.
With universal argument ARG, adds `--encrypt' flag."
    :override #'chezmoi-dired-add-marked-files
    (interactive "P")
    (dolist (file (dired-get-marked-files))
      (shell-command (concat chezmoi-command " add "
                             (if arg "--encrypt " "")
                             (shell-quote-argument file)))))

  (defun fr/chezmoi-dired-re-add-marked-files ()
    "Re-add files marked in Dired to source state."
    (interactive)
    (dolist (file (dired-get-marked-files))
      (shell-command (concat chezmoi-command " re-add "
                             (shell-quote-argument file)))))

  ;; Ported from Lillenne's fork: helpers and merge commands that upstream
  ;; no longer ships.
  (defun fr/chezmoi-source-file-p (file)
    "Return non-nil if FILE is in a chezmoi source directory."
    (and file (fr/chezmoi--source-dir-for-file file) t))

  (defun fr/chezmoi--source-find-file-h ()
    "Enable `chezmoi-mode' and target mode for source files."
    (when (and buffer-file-name
               (fr/chezmoi-source-file-p buffer-file-name))
      (when-let* ((mode (fr/chezmoi--target-major-mode buffer-file-name)))
        (unless (eq major-mode mode)
          (funcall mode)))
      (unless chezmoi-mode
        (chezmoi-mode 1))))

  (defun fr/chezmoi--template-inhibit-format-h ()
    "Skip formatting for chezmoi template source buffers."
    (fr/chezmoi--template-source-p buffer-file-name))

  (defun fr/chezmoi--tangle-config-h ()
    "Tangle source Org config after saving it and update main targets."
    (when (and buffer-file-name
               (fr/chezmoi--private-config-p buffer-file-name)
               (member (file-name-nondirectory buffer-file-name)
                       '("config.org" "overrides.org")))
      (let* ((source-dir (file-name-directory buffer-file-name))
             (target (concat (file-name-sans-extension
                              (file-name-nondirectory buffer-file-name))
                             ".el")))
        (fr/doom-tangle-config)
        (when (and (fr/chezmoi--main-source-p buffer-file-name)
                   (file-exists-p (expand-file-name target source-dir)))
          (chezmoi-write (expand-file-name target source-dir))))))

  (defun fr/chezmoi-template-file-p (file)
    "Return non-nil if FILE is a chezmoi template file.
Does not check if the file is managed by chezmoi."
    (chezmoi--template-file-p (if (fr/chezmoi-source-file-p file)
                                  file
                                (chezmoi-source-file file))))

  (defvar lil/chezmoi--merge-procs nil
    "List of active chezmoi merge processes.")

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

  (defun lil/chezmoi-merge-all ()
    "Run `chezmoi merge-all'."
    (interactive)
    (push (start-process-shell-command
           "chezmoi" nil (format "%s merge-all" chezmoi-command))
          lil/chezmoi--merge-procs))

  (defun lil/chezmoi-merge-quit ()
    "Kill all chezmoi merge processes started by `lil/chezmoi-merge'."
    (interactive)
    (dolist (process lil/chezmoi--merge-procs)
      (kill-process process))
    (setq lil/chezmoi--merge-procs nil))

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

  (when (modulep! :editor evil)
    (add-hook! chezmoi-mode #'fr/chezmoi--evil-h))

  (add-hook! chezmoi-mode #'fr/chezmoi--mode-overwrite-destination-h)

  (add-hook 'find-file-hook #'fr/chezmoi--source-find-file-h)
  (add-hook 'after-save-hook #'fr/chezmoi--tangle-config-h)
  (after! apheleia
    (add-hook 'apheleia-inhibit-functions
              #'fr/chezmoi--template-inhibit-format-h))
  (after! project
    ;; Run before projectile's project-projectile, which is added later.
    (fr/chezmoi-register-project-find)))

(when (modulep! :editor file-templates)
  (advice-add #'fr/file-templates-in-emacs-dirs-p
              :override #'fr/chezmoi--file-templates-in-emacs-dirs-p-a)
  (advice-add #'fr/file-templates-get-short-path
              :override #'fr/chezmoi--file-templates-get-short-path-a))

(add-hook! doom-after-modules-config :append #'fr/chezmoi--init-map-h)

(set-popup-rule! "^\\*chezmoi-diff\\*$"
  :side 'right :width 0.5 :slot 0 :ttl nil :quit t :select nil :modeline nil)

(set-popup-rule! "^\\*chezmoi-status\\*$"
  :side 'bottom :height 0.25 :slot 0 :ttl nil :quit t :select nil :modeline nil)

(when (modulep! :term ghostel)
  (after! ghostel
    (add-to-list 'ghostel-eval-cmds '("chezmoi-magit-status" chezmoi-magit-status))))
