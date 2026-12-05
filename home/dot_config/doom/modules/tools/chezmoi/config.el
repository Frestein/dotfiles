;;; tools/chezmoi/config.el -*- lexical-binding: t; -*-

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
    (when (and chezmoi-mode fr/chezmoi-mode-overwrite-destination)
      (add-hook! 'after-save-hook :local #'chezmoi-write)))

  ;; Overridden because `chezmoi managed' inexplicably includes .chezmoiscripts,
  ;; breaking `chezmoi-find' logic.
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
           (source-files
            (let ((default-directory fr/chezmoi-dir))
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

  ;; Extended to correctly handle hidden chezmoi files that are frequently
  ;; needed but missing from the original implementation.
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
    (if (string-prefix-p (expand-file-name fr/chezmoi-dir) (expand-file-name file))
        (find-file file)
      (let ((source-file (chezmoi-source-file file)))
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
    "Return non-nil if FILE is in the source state."
    (string-prefix-p (expand-file-name fr/chezmoi-dir) (expand-file-name file)))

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
    (let* ((relative (file-relative-name source-file fr/chezmoi-dir))
           (rev (string-trim
                 (shell-command-to-string
                  (format "git -C %s rev-parse --short HEAD"
                          (shell-quote-argument fr/chezmoi-dir)))))
           (temp-name (expand-file-name relative
                                        (expand-file-name rev temporary-file-directory))))
      (make-directory (file-name-directory temp-name) t)
      (with-temp-file temp-name
        (insert (shell-command-to-string
                 (format "git -C %s show %s"
                         (shell-quote-argument fr/chezmoi-dir)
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

  (add-hook! chezmoi-mode #'fr/chezmoi--mode-overwrite-destination-h))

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
