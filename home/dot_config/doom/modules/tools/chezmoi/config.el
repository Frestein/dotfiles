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

  (defadvice! fr/chezmoi-mode-a (fn &optional arg)
    "Keep automatic target sync enabled only for main source buffers."
    :around #'chezmoi-mode
    (funcall fn arg)
    (when (and chezmoi-mode
               (not (fr/chezmoi--main-source-p (buffer-file-name))))
      (remove-hook 'after-save-hook #'chezmoi-write t)))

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

  (defadvice! fr/chezmoi--dispatch-a (fn args)
    "Run `chezmoi--dispatch' with the current worktree source directory."
    :around #'chezmoi--dispatch
    (let* ((dir (fr/chezmoi--command-directory))
           (default-directory dir))
      (fr/chezmoi--set-dispatch-directory dir)
      (funcall fn args)))

  (defadvice! fr/chezmoi--run-command-dir-a (fn command)
    "Run `chezmoi--run-command' only in an existing directory."
    :around #'chezmoi--run-command
    (let ((default-directory
           (if (and (stringp default-directory)
                    (file-directory-p default-directory))
               default-directory
             (fr/chezmoi--command-directory))))
      (funcall fn command)))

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

  ;; Upstream's version uses `switch-to-buffer' (which ignores popup rules) and
  ;; lets the configured delta pager emit ANSI codes, so override both.
  (defadvice! fr/chezmoi-diff (arg)
    "View output of `chezmoi diff' in a diff-buffer.
If ARG is non-nil, switch to the diff-buffer."
    :override #'chezmoi-diff
    (interactive "i")
    (let* ((b (get-buffer-create "*chezmoi-diff*"))
           (dir (fr/chezmoi--command-directory)))
      (with-current-buffer b
        (setq default-directory dir)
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
