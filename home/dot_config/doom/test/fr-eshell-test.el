;;; test/fr-eshell-test.el --- Tests for Eshell configuration -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests for the Oh My Posh Eshell prompt.

;;; Code:

(require 'ansi-color)
(require 'cl-lib)
(require 'ert)
(require 'subr-x)
(require 'text-property-search)
(require 'xdg)

(defconst fr/eshell-test--doom-dir
  (expand-file-name ".." (file-name-directory (or load-file-name
                                                 buffer-file-name)))
  "Doom config directory containing the tangled fragments.")

(defconst fr/eshell-test--theme-file
  (expand-file-name "../oh-my-posh/themes/eshell.omp.toml"
                    fr/eshell-test--doom-dir)
  "Oh My Posh theme file used for the Eshell prompt.")

(defun fr/eshell-test--definitions (form)
  "Return definition forms collected from FORM."
  (cond
   ((and (consp form)
         (memq (car form)
               '(defun defvar defvar-local defcustom defconst)))
    (list form))
   ((and (consp form)
         (not (memq (car form) '(quote function use-package!))))
    (cl-mapcan #'fr/eshell-test--definitions form))
   (t nil)))

(defun fr/eshell-test--load-config ()
  "Load prompt definitions from the tangled Eshell fragment."
  (let ((file (expand-file-name "config/fr-eshell.el" fr/eshell-test--doom-dir)))
    (with-temp-buffer
      (insert-file-contents file)
      (goto-char (point-min))
      (let (definitions)
        (condition-case nil
            (while t
              (dolist (form (fr/eshell-test--definitions (read (current-buffer))))
                (push form definitions)))
          (end-of-file nil))
        (dolist (definition (nreverse definitions))
          (eval definition t))))))

(defun fr/eshell-test--prompt-regexp ()
  "Return the configured Eshell prompt regexp."
  (with-temp-buffer
    (insert-file-contents
     (expand-file-name "config/fr-eshell.el" fr/eshell-test--doom-dir))
    (goto-char (point-min))
    (re-search-forward "(setopt eshell-prompt-regexp ")
    (goto-char (match-beginning 0))
    (nth 2 (read (current-buffer)))))

(defmacro fr/eshell-test--with-omp (script &rest body)
  "Run BODY with a temporary oh-my-posh executing SCRIPT."
  (declare (indent 1))
  `(let* ((dir (make-temp-file "fr-eshell-test-" t))
          (executable (expand-file-name "oh-my-posh" dir))
          (exec-path (list dir))
          (fr/eshell-omp-theme-file (expand-file-name "theme.omp.toml" dir)))
     (unwind-protect
         (progn
           (with-temp-file executable
             (insert "#!/bin/sh\n" ,script))
           (set-file-modes executable #o755)
           (with-temp-file fr/eshell-omp-theme-file
             (insert "version = 4\n"))
           ,@body)
       (delete-directory dir t))))

(fr/eshell-test--load-config)

(ert-deftest fr-eshell-test-omp-split-top ()
  "Split the top prompt at the right-side marker."
  (should (equal (fr/eshell--omp-split-top "left \uE000   right")
                 '("left " . "right")))
  (should-not (fr/eshell--omp-split-top "no marker")))

(ert-deftest fr-eshell-test-omp-justify-groups ()
  "Fit prompt groups to width with align-to, dropping or truncation."
  (let* ((groups '("left" . "right"))
         (full (fr/eshell--omp-justify-groups groups 20))
         (dropped (fr/eshell--omp-justify-groups groups 8))
         (truncated (fr/eshell--omp-justify-groups
                     '("long-left" . "right") 5)))
    (should (equal (substring-no-properties full) "left right"))
    (should (equal (get-text-property 4 'display full)
                   '(space :align-to (- right (5 . width)))))
    (should (equal dropped "left"))
    (should (equal truncated "long…"))
    (should (= (string-width truncated) 5))))

(ert-deftest fr-eshell-test-omp-ansi ()
  "Translate ANSI sequences to face properties."
  (let* ((input "\e[31mred\e[0m plain")
         (ansi-color-context nil)
         (expected (get-text-property 0 'font-lock-face
                                      (ansi-color-apply input)))
         (result (fr/eshell--omp-ansi input)))
    (should (equal (substring-no-properties result) "red plain"))
    (should (equal (get-text-property 0 'face result) expected))
    (should-not (get-text-property 0 'font-lock-face result))
    (should-not (get-text-property 4 'face result)))
  (let* ((input "\e[1;31mred\e[0m plain")
         (ansi-color-context nil)
         (expected (get-text-property 0 'font-lock-face
                                      (ansi-color-apply input)))
         (result (fr/eshell--omp-ansi input)))
    (should (equal (substring-no-properties result) "red plain"))
    (should (equal (get-text-property 0 'face result) expected))
    (should-not (get-text-property 0 'font-lock-face result)))
  (let* ((input (propertize "red"
                            'font-lock-face
                            '((:foreground "red") (:weight bold))))
         (result (fr/eshell--omp-ansi input)))
    (should (equal (substring-no-properties result) "red"))
    (should (equal (get-text-property 0 'face result)
                   '(:foreground "red" :weight bold)))
    (should-not (get-text-property 0 'font-lock-face result))))

(ert-deftest fr-eshell-test-omp-refit ()
  "Refit the current prompt when the window width shrinks and grows."
  (with-temp-buffer
    (setq major-mode 'eshell-mode)
    (let* ((groups '("left" . "right"))
           (start (point)))
      (setq-local fr/eshell--omp-top-groups groups)
      (insert (fr/eshell--omp-justify-groups groups 20)
              "\n[I] ")
      (add-text-properties
       start (point)
       '(front-sticky (field)
         field prompt
         read-only t
         rear-nonsticky (read-only field)))
      (cl-labels
          ((top-line ()
             (save-excursion
               (goto-char start)
               (buffer-substring-no-properties start (line-end-position)))))
        (cl-letf (((symbol-function 'fr/eshell--omp-window-width)
                   (lambda (&optional _window) 8)))
          (fr/eshell--omp-refit-h))
        (should (equal (top-line) "left"))
        (should (eq (get-text-property start 'field) 'prompt))
        (should (eq (get-text-property start 'read-only) t))
        (cl-letf (((symbol-function 'fr/eshell--omp-window-width)
                   (lambda (&optional _window) 20)))
          (fr/eshell--omp-refit-h))
        (should (equal (top-line) "left right"))
        (should (equal (get-text-property (+ start 4) 'display)
                       '(space :align-to (- right (5 . width)))))))))

(ert-deftest fr-eshell-test-prompt-regexp ()
  "Match the bracketed prompt lines with the configured regexp."
  (let ((regexp (fr/eshell-test--prompt-regexp)))
    (should (string-match-p (concat regexp "\\'") "[I] "))
    (should (string-match-p (concat regexp "\\'") "[I] [1] "))
    (should-not (string-match-p regexp "[ ~/src/dotfiles] [ main]"))
    (should-not (string-match-p regexp "output text"))))

(ert-deftest fr-eshell-test-omp-theme-contract ()
  "Keep the Oh My Posh theme in sync with the prompt parser."
  (with-temp-buffer
    (insert-file-contents fr/eshell-test--theme-file)
    (let ((theme (buffer-string)))
      (should (string-match-p
               (regexp-quote (concat "template = \"" "\\uE000" "\""))
               theme)))
    (goto-char (point-min))
    (should (re-search-forward "POSH_VI_MODE" nil t))
    (let ((line (buffer-substring-no-properties
                 (line-beginning-position) (line-end-position))))
      (should (string-match "\\`template = \"\\(.*\\)\"\\'" line))
      (should (string-match-p
               (concat "\\`<#[0-9A-Fa-f]+>\\[</>"
                       "{{ if \\.Env\\.POSH_VI_MODE }}"
                       "{{ \\.Env\\.POSH_VI_MODE }}")
               (match-string 1 line))))))

(ert-deftest fr-eshell-test-omp-render ()
  "Render and align a successful Oh My Posh prompt."
  (fr/eshell-test--with-omp
      "cat <<'EOF'\nleft\uE000right\n[I] \nEOF\n"
    (with-temp-buffer
      (let ((fr/eshell--omp-warned nil))
        (cl-letf (((symbol-function 'fr/eshell--omp-window-width)
                   (lambda (&optional _window) 20))
                  ((symbol-function 'display-warning)
                   (lambda (&rest _args) (error "Unexpected warning"))))
          (let ((output (fr/eshell--omp-render 0)))
            (should output)
            (should (equal fr/eshell--omp-top-groups '("left" . "right")))
            (should (equal (get-text-property 4 'display output)
                           '(space :align-to (- right (5 . width)))))
            (should (eq (get-text-property
                         (+ (string-match "\n" output) 2)
                         'fr/eshell-mode-marker
                         output)
                        t))
            (should (equal (get-text-property
                            (+ (string-match "\n" output) 2)
                            'face
                            output)
                           '(:foreground "#B16286")))))))))

(ert-deftest fr-eshell-test-omp-render-trailing-newline ()
  "Handle a trailing blank line without an index error."
  (fr/eshell-test--with-omp
      "cat <<'EOF'\nleft\uE000right\n[I] \n\nEOF\n"
    (with-temp-buffer
      (let ((fr/eshell--omp-warned nil))
        (cl-letf (((symbol-function 'fr/eshell--omp-window-width)
                   (lambda (&optional _window) 20)))
          (should (stringp (fr/eshell--omp-render 0))))))))

(ert-deftest fr-eshell-test-omp-render-execution-time ()
  "Pass the last command duration to Oh My Posh in milliseconds."
  (let ((args-file (make-temp-file "fr-eshell-omp-args-")))
    (unwind-protect
        (fr/eshell-test--with-omp
            (format "printf '%%s\\n' \"$@\" > %s\ncat <<'EOF'\nleft\uE000right\n[I] \nEOF\n"
                    (shell-quote-argument args-file))
          (with-temp-buffer
            (setq fr/eshell--omp-last-command-duration 2.345)
            (should (fr/eshell--omp-render 0)))
          (with-temp-buffer
            (insert-file-contents args-file)
            (let ((args (split-string (buffer-string) "\n" t)))
              (should (member "--execution-time" args))
              (should (equal (cadr (member "--execution-time" args)) "2345")))))
      (delete-file args-file))))

(ert-deftest fr-eshell-test-omp-command-timing ()
  "Measure command duration from the Eshell command hooks."
  (with-temp-buffer
    (let ((times '(100.0 102.5)))
      (cl-letf (((symbol-function 'float-time)
                 (lambda () (pop times))))
        (fr/eshell--omp-start-command-h)
        (fr/eshell--omp-finish-command-h)
        (should (= fr/eshell--omp-last-command-duration 2.5))
        (should-not fr/eshell--omp-command-start)))))

(ert-deftest fr-eshell-test-omp-interactive-command ()
  "Detect interactive commands and git subcommands."
  (require 'eshell)
  (require 'em-term)
  (let ((eshell-visual-commands '("htop")))
    (should (fr/eshell--omp-interactive-command-p "nvim" nil))
    (should (fr/eshell--omp-interactive-command-p "/usr/bin/yazi" nil))
    (should (fr/eshell--omp-interactive-command-p "yy" nil))
    (should (fr/eshell--omp-interactive-command-p "htop" nil))
    (should (fr/eshell--omp-interactive-command-p
             "git" '("--no-pager" ("log"))))
    (should (fr/eshell--omp-interactive-command-p
             "git" '("--no-pager" ("-C" "repo" "diff"))))
    (should (fr/eshell--omp-interactive-command-p
             "git" '("--no-pager" ("rebase" "-i"))))
    (should (fr/eshell--omp-interactive-command-p
             "git" '("--no-pager" ("add" "--patch"))))
    (should-not (fr/eshell--omp-interactive-command-p "sleep" '("0.01")))
    (should-not (fr/eshell--omp-interactive-command-p
                 "git" '("--no-pager" ("push" "origin" "log"))))))

(ert-deftest fr-eshell-test-omp-command-timing-interactive ()
  "Clear the duration of the last interactive Eshell command."
  (require 'eshell)
  (with-temp-buffer
    (let ((eshell-last-command-name "nvim")
          (eshell-last-arguments '("file")))
      (setq-local fr/eshell--omp-last-command-duration 9.0)
      (fr/eshell--omp-start-command-h)
      (fr/eshell--omp-finish-command-h)
      (should-not fr/eshell--omp-last-command-duration)
      (should-not fr/eshell--omp-command-start))))

(ert-deftest fr-eshell-test-omp-timer-hooks ()
  "Install Oh My Posh timing hooks in Eshell buffers."
  (require 'eshell)
  (with-temp-buffer
    (fr/eshell--init-timer-h)
    (should (memq #'fr/eshell--omp-start-command-h eshell-pre-command-hook))
    (should (memq #'fr/eshell--omp-finish-command-h eshell-post-command-hook))))

(ert-deftest fr-eshell-test-omp-warns-once-when-missing ()
  "Warn once and return nil when Oh My Posh is unavailable."
  (let* ((dir (make-temp-file "fr-eshell-test-" t))
         (exec-path (list dir)))
    (unwind-protect
        (with-temp-buffer
          (let ((fr/eshell--omp-warned nil)
                (warnings nil))
            (cl-letf (((symbol-function 'display-warning)
                       (lambda (type message &optional level)
                         (push (list type message level) warnings))))
              (should-not (fr/eshell--omp-render 0))
              (should-not (fr/eshell--omp-render 0))
              (should (= (length warnings) 1))
              (should (eq (car (car warnings)) 'eshell))
              (should (string-match-p "executable not found"
                                      (nth 1 (car warnings))))
              (should (eq (nth 2 (car warnings)) :warning)))))
      (delete-directory dir t))))

(ert-deftest fr/eshell-test-omp-warns-once-on-failure ()
  "Warn once and return nil when Oh My Posh fails."
  (fr/eshell-test--with-omp "exit 2\n"
    (with-temp-buffer
      (let ((fr/eshell--omp-warned nil)
            (warnings nil))
        (cl-letf (((symbol-function 'display-warning)
                   (lambda (type message &optional level)
                     (push (list type message level) warnings)))
                  ((symbol-function 'fr/eshell--omp-window-width)
                   (lambda (&optional _window) 80)))
          (should-not (fr/eshell--omp-render 0))
          (should-not fr/eshell--omp-top-groups)
          (should (= (length warnings) 1))
          (should (string-match-p "exit status 2"
                                  (nth 1 (car warnings))))
          (should-not (fr/eshell--omp-render 0))
          (should (= (length warnings) 1)))))))

;;; fr-eshell-test.el ends here
