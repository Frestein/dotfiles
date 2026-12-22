;;; config/fr-magit.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :tools magit)
  (setopt magit-repository-directories `(("~/Projects" . 2)
                                         (,(xdg-user-dir "DOCUMENTS") . 1)
                                         ("~/.local/share/chezmoi" . 1)))
  (setopt magit-clone-default-directory "~/Projects/git/")

  (after! magit
    ;; HACK: Override magit-log defaults
    (put 'magit-log-mode 'magit-log-default-arguments
         '("--graph" "-n256" "--decorate" "--color" "--show-signature"))

    ;; New worktree branches have no upstream, so Magit shows "Recent commits"
    ;; using the `unpushed' section type; show it instead of folding it.
    (setopt magit-section-initial-visibility-alist
            '((stashes . hide)
              (unpushed . show))))

  (defvar fr/magit-dedicated--frame nil
    "Frame used by the dedicated Magit session.")

  (defun fr/magit-dedicated--frame-p (frame)
    "Return non-nil when FRAME belongs to a dedicated Magit session."
    (or (eq frame fr/magit-dedicated--frame)
        (and (frame-live-p frame)
             (frame-parameter frame 'magit-dedicated))))

  (defun fr/magit-dedicated--no-associate-a (fn frame &optional new-frame-p)
    "Skip workspace association for dedicated Magit frames."
    (unless (fr/magit-dedicated--frame-p frame)
      (funcall fn frame new-frame-p)))

  (defun fr/magit-dedicated--skip-persp-delete-a (fn frame)
    "Skip persp frame hook for dedicated Magit frames."
    (unless (fr/magit-dedicated--frame-p frame)
      (funcall fn frame)))

  (defun fr/magit-dedicated--skip-workspaces-delete-a (fn &optional frame)
    "Skip workspace deletion hook for dedicated Magit frames."
    (unless (fr/magit-dedicated--frame-p (or frame (selected-frame)))
      (funcall fn frame)))

  (advice-add #'+workspaces-associate-frame-fn :around #'fr/magit-dedicated--no-associate-a)
  (advice-add #'persp-delete-frame :around #'fr/magit-dedicated--skip-persp-delete-a)
  (advice-add #'+workspaces-delete-associated-workspace-h :around #'fr/magit-dedicated--skip-workspaces-delete-a)

  (defun fr/magit-dedicated--bury-a (fn &optional kill-buffer)
    "Close the dedicated Magit frame when quitting its status buffer."
    (if (and (fr/magit-dedicated--frame-p (selected-frame))
             (eq major-mode 'magit-status-mode))
        (progn
          (when kill-buffer (kill-buffer))
          (delete-frame))
      (funcall fn kill-buffer)))

  (advice-add #'+magit/quit :around #'fr/magit-dedicated--bury-a)
  (advice-add #'magit-mode-bury-buffer :around #'fr/magit-dedicated--bury-a)

  (defun fr/magit-dedicated (dir)
    "Open Magit for DIR in a TTY frame closed with `q'."
    (interactive "D")
    (setq fr/magit-dedicated--frame (selected-frame))
    (magit-status dir)))

(when (modulep! :tools magit)
  (after! magit
    (defun fr/magit--worktree-for-current-revision ()
      "Return the worktree directory matching the current revision buffer.
Return nil when no worktree has the revision's branch or commit checked out."
      (when (derived-mode-p 'magit-revision-mode)
        (let ((rev (bound-and-true-p magit-buffer-revision))
              (oid (bound-and-true-p magit-buffer-revision-oid)))
          (when (stringp rev)
            (let ((branch-rev (if (string-prefix-p "refs/heads/" rev)
                                  (substring rev (length "refs/heads/"))
                                rev)))
              (or (cl-loop
                   for wt in (magit-list-worktrees)
                   for branch = (nth 2 wt)
                   when (and branch (equal branch branch-rev))
                   return (nth 0 wt))
                  (and (stringp oid)
                       (cl-loop
                        for wt in (magit-list-worktrees)
                        for commit = (nth 1 wt)
                        when (and commit
                                  (equal (downcase commit) (downcase oid)))
                        return (nth 0 wt)))))))))

    (defadvice! fr/magit--visit-worktree-file-in-own-worktree-a
        (fn force-worktree &optional display)
      "Call FN with FORCE-WORKTREE and DISPLAY in the matching worktree."
      :around #'magit-diff-visit-file--internal
      (let ((worktree (and force-worktree
                           (fr/magit--worktree-for-current-revision))))
        (if worktree
            (let ((default-directory worktree))
              (funcall fn force-worktree display))
          (funcall fn force-worktree display))))))

(when (modulep! :tools magit)
  (defun fr/magit--init-map-h ()
    "Initialize Magit keybindings."
    (map! :map magit-status-mode-map
          :n "gw" #'magit-worktree-status
          :n "gW" #'magit-worktree)
    (map! :map magit-refs-mode-map
          :n "S-<return>" #'fr/magit-refs-status-at-point
          :n "S-RET" #'fr/magit-refs-status-at-point))

  (add-hook! 'magit-status-mode-hook :append #'fr/magit--init-map-h)
  (add-hook! 'magit-refs-mode-hook :append #'fr/magit--init-map-h)

  (after! magit
    (defun fr/magit-refs-status-at-point ()
      "Open Magit status for the branch or worktree at point."
      (interactive)
      (let* ((branch (magit-section-value-if 'branch))
             (branch (and (stringp branch)
                          (if (string-prefix-p "refs/heads/" branch)
                              (substring branch (length "refs/heads/"))
                            branch)))
             (worktree (and branch
                            (cl-loop
                             for wt in (magit-list-worktrees)
                             for wt-branch = (nth 2 wt)
                             when (equal wt-branch branch)
                             return (nth 0 wt)))))
        (cond
         ((not branch)
          (call-interactively #'magit-show-commit))
         (worktree
          (if (file-equal-p worktree (magit-toplevel))
              (magit-status worktree)
            (magit-worktree-status worktree)))
         ((magit-local-branch-p branch)
          (when (y-or-n-p (format "Branch %s has no worktree; create one? "
                                  branch))
            (magit-worktree-checkout
             (magit--read-worktree-directory branch)
             branch)))
         (t
          (magit-show-commit branch)))))))

(use-package! magit-delta
  :when (and (modulep! :tools magit +delta)
             (executable-find "delta"))
  :hook (magit-mode . magit-delta-mode)
  :config
  (setopt magit-delta-default-dark-theme "gruvbox-dark")
  (setopt magit-delta-default-light-theme "gruvbox-light")
  (setopt magit-delta-hide-plus-minus-markers nil))

(use-package! magit-todos
  :when (and (modulep! :tools magit)
             (modulep! :ui hl-todo))
  :after magit
  :custom
  (magit-todos-ignored-keywords '("NOTE" "INFO" "MAYBE" "HACK" "TEMP"
                                  "KLUDGE" "DONT" "OKAY" "PROG" "THEM"
                                  "NEXT" "DONE"))
  (magit-todos-exclude-globs '(".git/"
                              "home/dot_config/doom/modules/*/*/README.org"))
  :config
  (magit-todos-mode 1)

  (defun fr/magit-todos--disable-in-org-dir-h ()
    "Disable magit-todos in Magit buffers for the org directory repository."
    (let ((toplevel (magit-toplevel)))
      (when (and toplevel
                 (bound-and-true-p org-directory)
                 (file-in-directory-p toplevel org-directory))
        (setq-local magit-status-sections-hook
                    (remove #'magit-todos--insert-todos
                            magit-status-sections-hook)))))

  (add-hook! 'magit-mode-hook #'fr/magit-todos--disable-in-org-dir-h))
