;;; tools/chezmoi/test/chezmoi-test.el --- Tests for chezmoi module helpers -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests for source-aware Doom private config paths.

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'project)
(require 'subr-x)

(defun chezmoi-test--git-env ()
  "Return an environment isolated from outer git variables."
  (append '("GIT_CONFIG_NOSYSTEM=1"
            "GIT_CONFIG_GLOBAL=/dev/null"
            "GIT_TERMINAL_PROMPT=0")
          (cl-remove-if (lambda (entry)
                          (string-prefix-p "GIT_" entry))
                        process-environment)))

(defun chezmoi-test--git (repo &rest args)
  "Run git ARGS in REPO and return its trimmed output."
  (let ((process-environment (chezmoi-test--git-env)))
    (with-temp-buffer
      (unless (zerop (apply #'call-process "git" nil t nil "-C" repo args))
        (error "git %S failed: %s" args (buffer-string)))
      (string-trim (buffer-string)))))

(load (expand-file-name "../autoload/projects.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)
(unless (fboundp 'chezmoi--locally)
  (defmacro chezmoi--locally (&rest body)
    `(progn ,@body)))
(unless (fboundp 'chezmoi--template-file-p)
  (defun chezmoi--template-file-p (file)
    "Return non-nil if source FILE is a chezmoi template."
    (and file
         (or (string-suffix-p ".tmpl" file)
             (string-match-p "/\\.chezmoitemplates/" file)))))
(load (expand-file-name "../autoload/files.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)
(load (expand-file-name "../autoload/commands.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(defvar fr/chezmoi-dir)

(ert-deftest chezmoi-test-source-dir-in ()
  "Resolve source and private config directories inside a worktree."
  (let ((root (make-temp-file "chezmoi-test-" t)))
    (unwind-protect
        (let ((worktree (expand-file-name "work" root)))
          (make-directory (expand-file-name "work/home/dot_config/doom" root) t)
          (with-temp-file (expand-file-name "work/.chezmoiroot" root)
            (insert "home\n"))
          (should
           (equal (fr/chezmoi--source-dir-in worktree)
                  (file-name-as-directory (expand-file-name "work/home" root))))
          (should
           (equal (fr/chezmoi--private-config-dir-in worktree)
                  (file-name-as-directory
                   (expand-file-name "work/home/dot_config/doom" root)))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-private-config-dir-defaults-to-main ()
  "Fall back to the main source when no worktree contains the buffer."
  (let ((fr/chezmoi-dir "/tmp/chezmoi-main/home/"))
    (cl-letf (((symbol-function 'fr/chezmoi--current-worktree-root)
               (lambda () nil)))
      (should
       (equal (fr/chezmoi-private-config-dir)
              "/tmp/chezmoi-main/home/dot_config/doom/")))))

(ert-deftest chezmoi-test-private-config-dir-uses-current-worktree ()
  "Use the worktree containing the current buffer."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (worktree (expand-file-name "work" root))
         (fr/chezmoi-dir "/tmp/chezmoi-main/home/"))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "work/home/dot_config/doom" root) t)
          (with-temp-file (expand-file-name "work/.chezmoiroot" root)
            (insert "home\n"))
          (cl-letf (((symbol-function 'fr/chezmoi--current-worktree-root)
                     (lambda () worktree)))
            (should
             (equal (fr/chezmoi-private-config-dir)
                    (file-name-as-directory
                     (expand-file-name "work/home/dot_config/doom" root))))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-private-config-dir-prompts-for-worktree ()
  "Prompt for a worktree and return its source Doom config directory."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (main (expand-file-name "main" root))
         (linked (expand-file-name "linked" root))
         (fr/chezmoi-dir "/tmp/chezmoi-main/home/")
         prompt-args)
    (unwind-protect
        (progn
          (dolist (repo (list main linked))
            (make-directory (expand-file-name "home/dot_config/doom" repo) t)
            (with-temp-file (expand-file-name ".chezmoiroot" repo)
              (insert "home\n")))
          (cl-letf (((symbol-function 'fr/chezmoi--current-worktree-root)
                     (lambda () nil))
                    ((symbol-function 'fr/chezmoi--main-repo-dir)
                     (lambda () main))
                    ((symbol-function 'fr/chezmoi--worktree-roots)
                     (lambda () (list main linked)))
                    ((symbol-function 'completing-read)
                     (lambda (&rest args)
                       (setq prompt-args args)
                       linked)))
            (should
             (equal (fr/chezmoi-private-config-dir t)
                    (file-name-as-directory
                     (expand-file-name "linked/home/dot_config/doom" root))))
            (should (equal (nth 0 prompt-args) "Chezmoi worktree: "))
            (should (equal (nth 6 prompt-args) main))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-source-file-helpers ()
  "Detect main, linked and private-config source files."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (main (expand-file-name "main" root))
         (linked (expand-file-name "linked" root))
         (fr/chezmoi-dir (file-name-as-directory
                          (expand-file-name "home" main))))
    (unwind-protect
        (progn
          (dolist (repo (list main linked))
            (make-directory (expand-file-name "home/dot_config/doom" repo) t)
            (make-directory (expand-file-name "home/dot_config/mpv" repo) t)
            (with-temp-file (expand-file-name ".chezmoiroot" repo)
              (insert "home\n")))
          (cl-letf (((symbol-function 'fr/chezmoi--worktree-root-for-dir)
                     (lambda (dir)
                       (let ((dir (file-name-as-directory
                                   (expand-file-name dir))))
                         (cond
                          ((string-prefix-p
                            (file-name-as-directory main) dir) main)
                          ((string-prefix-p
                            (file-name-as-directory linked) dir) linked))))))
            (let ((main-config (expand-file-name
                                "home/dot_config/doom/config.org" main))
                  (linked-config (expand-file-name
                                  "home/dot_config/doom/config.org" linked))
                  (linked-mpv (expand-file-name
                               "home/dot_config/mpv/mpv.conf" linked)))
              (should (equal (fr/chezmoi--source-dir-for-file main-config)
                             fr/chezmoi-dir))
              (should (equal (fr/chezmoi--source-dir-for-file linked-config)
                             (file-name-as-directory
                              (expand-file-name "home" linked))))
              (should (fr/chezmoi--main-source-p main-config))
              (should-not (fr/chezmoi--main-source-p linked-config))
              (should (fr/chezmoi--linked-source-p linked-config))
              (should-not (fr/chezmoi--linked-source-p main-config))
              (should (fr/chezmoi--private-config-p linked-config))
              (should-not (fr/chezmoi--private-config-p linked-mpv)))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-target-basename ()
  "Derive target names from encoded source basenames."
  (should (equal (fr/chezmoi--target-basename "dot_luarc.json")
                 ".luarc.json"))
  (should (equal (fr/chezmoi--target-basename "private_config.toml")
                 "config.toml"))
  (should (equal (fr/chezmoi--target-basename
                  "private_advanced-content-blocker.user.js.tmpl")
                 "advanced-content-blocker.user.js"))
  (should (equal (fr/chezmoi--target-basename "executable_script")
                 "script"))
  (should-not (fr/chezmoi--target-basename "plain.toml"))
  (should-not (fr/chezmoi--target-basename "config.org")))

(ert-deftest chezmoi-test-target-major-mode ()
  "Select a mode from the target basename of a template source file."
  (let ((auto-mode-alist '(("\\.test\\'" . my-test-mode))))
    (should (eq (fr/chezmoi--target-major-mode "/tmp/config.test.tmpl")
                'my-test-mode))))

(ert-deftest chezmoi-test-template-source-p ()
  "Detect chezmoi template source files."
  (cl-letf (((symbol-function 'fr/chezmoi--source-dir-for-file)
             (lambda (file)
               (and (string-prefix-p "/tmp/src/" file) "/tmp/src/"))))
    (should (fr/chezmoi--template-source-p "/tmp/src/foo.tmpl"))
    (should (fr/chezmoi--template-source-p
             "/tmp/src/.chezmoitemplates/foo"))
    (should-not (fr/chezmoi--template-source-p "/tmp/src/foo.py"))
    (should-not (fr/chezmoi--template-source-p "/tmp/other/foo.tmpl"))))

(ert-deftest chezmoi-test-source-dir ()
  "Resolve the current worktree source directory or fall back to main."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (linked (expand-file-name "work" root))
         (linked-home (file-name-as-directory
                       (expand-file-name "work/home" root)))
         (fr/chezmoi-dir "/tmp/chezmoi-main/home/"))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "work/home/dot_config/doom" root) t)
          (with-temp-file (expand-file-name "work/.chezmoiroot" root)
            (insert "home\n"))
          (cl-letf (((symbol-function 'fr/chezmoi--current-worktree-root)
                     (lambda () linked)))
            (should (equal (fr/chezmoi-source-dir) linked-home)))
          (cl-letf (((symbol-function 'fr/chezmoi--current-worktree-root)
                     (lambda () nil)))
            (should (equal (fr/chezmoi-source-dir) fr/chezmoi-dir))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-worktree-roots-filters-missing ()
  "Drop worktree roots whose directories no longer exist."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (existing (expand-file-name "existing" root))
         (missing (expand-file-name "missing" root)))
    (unwind-protect
        (progn
          (make-directory existing t)
          (cl-letf (((symbol-function 'fr/chezmoi--main-repo-dir)
                     (lambda () existing))
                    ((symbol-function 'process-lines)
                     (lambda (&rest args)
                       (should (equal args
                                      '("git" "worktree" "list" "--porcelain")))
                       (list (format "worktree %s" existing)
                             (format "worktree %s" missing)
                             "branch refs/heads/main"))))
            (should (equal (fr/chezmoi--worktree-roots)
                           (list existing)))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-command-directory ()
  "Use a preferred directory or a valid source fallback."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (source (file-name-as-directory (expand-file-name "source" root)))
         (preferred (file-name-as-directory (expand-file-name "preferred" root)))
         (stale (expand-file-name "stale" root))
         (fr/chezmoi-dir (file-name-as-directory
                          (expand-file-name "main" root))))
    (unwind-protect
        (progn
          (make-directory source t)
          (make-directory preferred t)
          (make-directory fr/chezmoi-dir t)
          (cl-letf (((symbol-function 'fr/chezmoi-source-dir)
                     (lambda (&optional _) source)))
            (should (equal (fr/chezmoi--command-directory) source))
            (should (equal (fr/chezmoi--command-directory preferred)
                           preferred))
            (should (equal (fr/chezmoi--command-directory stale) source)))
          (cl-letf (((symbol-function 'fr/chezmoi-source-dir)
                     (lambda (&optional _) stale)))
            (should (equal (fr/chezmoi--command-directory) fr/chezmoi-dir))
            (let ((fr/chezmoi-dir (expand-file-name "missing-main/" root)))
              (should (equal (fr/chezmoi--command-directory)
                             temporary-file-directory)))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-command-buffer ()
  "Reset the default directory of a persistent command buffer."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (old (file-name-as-directory (expand-file-name "old" root)))
         (new (file-name-as-directory (expand-file-name "new" root)))
         (name "*chezmoi-command-buffer-test*")
         (buffer (get-buffer-create name)))
    (unwind-protect
        (progn
          (make-directory old t)
          (make-directory new t)
          (with-current-buffer buffer
            (setq default-directory old))
          (cl-letf (((symbol-function 'fr/chezmoi--command-directory)
                     (lambda (&optional _) new)))
            (should (eq (fr/chezmoi--command-buffer name) buffer))
            (should (equal (with-current-buffer buffer default-directory)
                           new))))
      (when (buffer-live-p buffer)
        (kill-buffer buffer))
      (delete-directory root t))))

(ert-deftest chezmoi-test-set-dispatch-directory ()
  "Reset the persistent chezmoi dispatch buffer directory."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (old (file-name-as-directory (expand-file-name "old" root)))
         (new (file-name-as-directory (expand-file-name "new" root)))
         (buffer (get-buffer-create "*chezmoi*")))
    (unwind-protect
        (progn
          (make-directory old t)
          (make-directory new t)
          (with-current-buffer buffer
            (setq default-directory old))
          (should (equal (fr/chezmoi--set-dispatch-directory new) new))
          (should (equal (with-current-buffer buffer default-directory)
                         new)))
      (when (buffer-live-p buffer)
        (kill-buffer buffer))
      (delete-directory root t))))

(ert-deftest chezmoi-test-dispatch-in-directory ()
  "Refresh the dispatch buffer and inherit the command directory."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (old (file-name-as-directory (expand-file-name "old" root)))
         (new (file-name-as-directory (expand-file-name "new" root)))
         (buffer (get-buffer-create "*chezmoi*"))
         seen)
    (unwind-protect
        (progn
          (make-directory old t)
          (make-directory new t)
          (with-current-buffer buffer
            (setq default-directory old))
          (cl-letf (((symbol-function 'fr/chezmoi--command-directory)
                     (lambda (&optional _) new)))
            (should (equal
                     (fr/chezmoi--dispatch-in-directory
                      (lambda (arg)
                        (setq seen (list arg default-directory))
                        arg)
                      "managed")
                     "managed"))
            (should (equal seen (list "managed" new)))
            (should (equal (with-current-buffer buffer default-directory)
                           new))
            (kill-buffer buffer)
            (fr/chezmoi--dispatch-in-directory
             (lambda (_args)
               (setq seen (with-current-buffer (get-buffer-create "*chezmoi*")
                            default-directory))
               "managed")
             "managed")
            (should (equal seen new))))
      (when-let* ((live (get-buffer "*chezmoi*")))
        (kill-buffer live))
      (delete-directory root t))))

(ert-deftest chezmoi-test-status-resets-command-directory ()
  "Reset the status buffer directory before running chezmoi."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (stale (file-name-as-directory
                 (expand-file-name "old/home/dot_config/doom/" root)))
         (dir (file-name-as-directory (expand-file-name "new/home/" root)))
         (buffer (get-buffer-create "*chezmoi-status*"))
         captured)
    (unwind-protect
        (progn
          (make-directory stale t)
          (make-directory dir t)
          (with-current-buffer buffer
            (setq default-directory stale))
          (cl-letf (((symbol-function 'fr/chezmoi-source-dir)
                     (lambda (&optional _) dir))
                    ((symbol-function 'chezmoi-status)
                     (lambda (&optional _)
                       (setq captured (with-current-buffer buffer
                                        default-directory))
                       buffer))
                    ((symbol-function 'fr/chezmoi--show-buffer)
                     (lambda (buf _arg) buf)))
            (fr/chezmoi-status nil))
          (should (equal captured dir))
          (should (equal (with-current-buffer buffer default-directory)
                         dir)))
      (when (buffer-live-p buffer)
        (kill-buffer buffer))
      (delete-directory root t))))

(ert-deftest chezmoi-test-project-find ()
  "Return per-app project roots for source config directories."
  (let* ((root (make-temp-file "chezmoi-test-" t))
         (worktree (expand-file-name "work" root))
         (hypr (expand-file-name "work/home/dot_config/hypr" root)))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "work/home/dot_config/hypr/lua" root) t)
          (make-directory (expand-file-name "work/home/dot_config/yazi" root) t)
          (with-temp-file (expand-file-name "work/.chezmoiroot" root)
            (insert "home\n"))
          (cl-letf (((symbol-function 'fr/chezmoi--worktree-root-for-dir)
                     (lambda (dir)
                       (let ((dir (file-name-as-directory
                                   (expand-file-name dir))))
                         (when (string-prefix-p
                                (file-name-as-directory worktree) dir)
                           worktree)))))
            (should
             (equal (fr/chezmoi--app-project-root
                     (expand-file-name "work/home/dot_config/hypr/lua" root))
                    (file-name-as-directory hypr)))
            (should
             (equal (cdr (fr/chezmoi-project-find hypr))
                    (file-name-as-directory hypr)))
            (should-not
             (fr/chezmoi--app-project-root
              (expand-file-name "work/home/dot_config" root)))
            (should-not
             (fr/chezmoi--app-project-root
              (expand-file-name "work/home/other" root)))
            (should-not (fr/chezmoi-project-find root))
            (with-temp-buffer
              (setq buffer-file-name
                    (expand-file-name
                     "work/home/dot_config/hypr/binds.lua" root))
              (should
               (equal (cdr (fr/chezmoi-project-find worktree))
                      (file-name-as-directory hypr))))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-project-find-hook-priority ()
  "Register the source finder before projectile's project finder."
  (let ((project-find-functions nil))
    (fr/chezmoi-register-project-find)
    (add-hook 'project-find-functions #'project-projectile)
    (should (eq (car project-find-functions) #'fr/chezmoi-project-find))))

(ert-deftest chezmoi-test-real-git-worktrees ()
  "Resolve source directories and project roots in real git worktrees."
  (let* ((process-environment (chezmoi-test--git-env))
         (root (make-temp-file "chezmoi-test-" t))
         (main (expand-file-name "main" root))
         (linked (expand-file-name "linked worktree" root)))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "home/dot_config/doom" main) t)
          (make-directory (expand-file-name "home/dot_config/hypr" main) t)
          (with-temp-file (expand-file-name ".chezmoiroot" main)
            (insert "home\n"))
          (with-temp-file (expand-file-name "home/dot_config/doom/init.el" main)
            (insert ";; init\n"))
          (with-temp-file
              (expand-file-name "home/dot_config/hypr/binds.lua" main)
            (insert "-- binds\n"))
          (chezmoi-test--git main "init" "-q" "-b" "main")
          (chezmoi-test--git main "add" "-A")
          (chezmoi-test--git main
                             "-c" "user.name=Test"
                             "-c" "user.email=test@example.com"
                             "-c" "commit.gpgsign=false"
                             "commit" "--no-verify" "-q" "-m" "initial")
          (chezmoi-test--git main "worktree" "add" "-q" "-b" "feature" linked)
          (let* ((main-home (file-name-as-directory
                             (expand-file-name "home" main)))
                 (linked-home (file-name-as-directory
                               (expand-file-name "home" linked)))
                 (fr/chezmoi-dir main-home)
                 (linked-file (expand-file-name
                               "home/dot_config/hypr/binds.lua" linked)))
            (should
             (equal (fr/chezmoi--worktree-root-for-dir
                     (file-name-directory linked-file))
                    (expand-file-name linked)))
            (with-temp-buffer
              (setq buffer-file-name linked-file)
              (should (equal (fr/chezmoi-source-dir) linked-home)))
            (should
             (equal (cdr (fr/chezmoi-project-find
                          (expand-file-name "home/dot_config/hypr" linked)))
                    (file-name-as-directory
                     (expand-file-name "home/dot_config/hypr" linked))))
            (with-temp-buffer
              (setq buffer-file-name
                    (expand-file-name "home/dot_config/hypr/binds.lua" main))
              (should
               (equal (cdr (fr/chezmoi-project-find main))
                      (file-name-as-directory
                       (expand-file-name "home/dot_config/hypr" main)))))))
      (delete-directory root t))))

(ert-deftest chezmoi-test-read-file-absolute ()
  "Return absolute completion candidates for private config files."
  (let ((files (list "/tmp/chezmoi/config.org"
                     "/tmp/chezmoi/init.el"))
        (completing-read-function
         (lambda (_prompt collection &rest _)
           (car (all-completions "" collection)))))
    (should (equal (fr/chezmoi--read-file-absolute
                    "Find file" files nil 'file-name-history)
                   "/tmp/chezmoi/config.org"))))

(ert-deftest chezmoi-test-tangle-config ()
  "Tangle all elisp blocks in the private Org sources in the worktree."
  (let ((root (make-temp-file "chezmoi-test-" t)))
    (unwind-protect
        (progn
          (with-temp-file (expand-file-name "config.org" root)
            (insert "* One\n#+begin_src elisp\n(setq a 1)\n#+end_src\n"
                    "* Two\n#+begin_src elisp :tangle yes\n(setq b 2)\n#+end_src\n"
                    "* Split\n#+begin_src elisp :tangle config/fr-split.el\n(setq d 4)\n#+end_src\n"
                    "* Packages\n#+begin_src elisp :tangle packages.el\n"
                    ";; Generated from config.org - do not edit directly.\n"
                    "(package! foo)\n#+end_src\n"
                    "* Init\n#+begin_src elisp :tangle init.el\n"
                    ";; Generated from config.org - do not edit directly.\n"
                    "(doom! :input layout-bindings)\n#+end_src\n"))
          (with-temp-file (expand-file-name "overrides.org" root)
            (insert "* Override\n#+begin_src elisp\n(setq c 3)\n#+end_src\n"))
          (let ((result
                 (cl-letf (((symbol-function 'fr/chezmoi-private-config-dir)
                            (lambda (&optional _prompt) root)))
                   (fr/doom-tangle-config))))
            (let ((tangled (with-temp-buffer
                             (insert-file-contents
                              (expand-file-name "config.el" root))
                             (buffer-string)))
                  (split (with-temp-buffer
                           (insert-file-contents
                            (expand-file-name "config/fr-split.el" root))
                           (buffer-string)))
                  (packages (with-temp-buffer
                              (insert-file-contents
                               (expand-file-name "packages.el" root))
                              (buffer-string)))
                  (init (with-temp-buffer
                          (insert-file-contents
                           (expand-file-name "init.el" root))
                          (buffer-string)))
                  (overrides (with-temp-buffer
                               (insert-file-contents
                                (expand-file-name
                                 "config/fr-overrides.el" root))
                               (buffer-string))))
              (should (string-match-p "(setq a 1)" tangled))
              (should (string-match-p "(setq b 2)" tangled))
              (should (string-match-p "(setq d 4)" split))
              (should (string-match-p "Generated from config.org" packages))
              (should (string-match-p "(package! foo)" packages))
              (should (string-match-p "Generated from config.org" init))
              (should (string-match-p "(doom! :input layout-bindings)" init))
              (should (string-match-p "(setq c 3)" overrides))
              (should (member (expand-file-name "config.el" root) result))
              (should (member (expand-file-name "config/fr-split.el" root)
                              result))
              (should (member (expand-file-name "init.el" root) result))
              (should (member (expand-file-name "packages.el" root) result))
              (should (member
                       (expand-file-name "config/fr-overrides.el" root)
                       result)))))
      (delete-directory root t))))

;;; chezmoi-test.el ends here
