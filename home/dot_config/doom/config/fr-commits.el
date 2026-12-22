;;; config/fr-commits.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :tools magit)
  (after! magit
    (defgroup fr/git-commit nil
      "Conventional Commit completion in Git commit buffers."
      :group 'magit)

    (defcustom fr/git-commit-types
      '("feat" "fix" "docs" "style" "refactor" "perf" "test"
        "build" "ci" "cd" "chore" "revert")
      "Commit types offered when `prek.toml' declares none."
      :type '(repeat string)
      :group 'fr/git-commit)

    (defcustom fr/git-commit-type-descriptions
      '(("feat" . "new feature")
        ("fix" . "bug fix")
        ("docs" . "documentation")
        ("style" . "formatting")
        ("refactor" . "restructure")
        ("perf" . "performance")
        ("test" . "tests")
        ("build" . "build system")
        ("ci" . "continuous integration")
        ("cd" . "continuous delivery")
        ("chore" . "maintenance")
        ("revert" . "revert"))
      "Short descriptions shown next to commit types."
      :type '(alist :key-type string :value-type string)
      :group 'fr/git-commit)

    (defcustom fr/git-commit-multi-scope nil
      "Whether scope completion continues after a comma.
When nil, only the first scope in a header is completed."
      :type 'boolean
      :group 'fr/git-commit)

    (defcustom fr/git-commit-history-limit 1000
      "Maximum number of commits read from history for scopes."
      :type 'natnum
      :group 'fr/git-commit)

    (defvar-local fr/git-commit--toplevel nil
      "Cached repository root of the current commit buffer.")

    (defvar-local fr/git-commit--prek 'unspecified
      "Cached (TYPES . SCOPES) from prek.toml, or `unspecified'.")

    (defvar-local fr/git-commit--scopes nil
      "Cached Conventional Commit scopes for the current commit buffer.")

    (defun fr/git-commit--reset-cache ()
      "Drop cached completion data for a new commit message."
      (setq fr/git-commit--toplevel nil
            fr/git-commit--prek 'unspecified
            fr/git-commit--scopes nil))

    (add-hook 'git-commit-setup-hook #'fr/git-commit--reset-cache)

    (defun fr/git-commit--get-toplevel ()
      "Return and cache the repository root."
      (or fr/git-commit--toplevel
          (setq fr/git-commit--toplevel (magit-toplevel))))

    (defun fr/git-commit--read-prek ()
      "Return (TYPES . SCOPES) declared in prek.toml.
Return nil when the file or its conventional hook is absent."
      (when-let* ((toplevel (fr/git-commit--get-toplevel))
                  (file (expand-file-name "prek.toml" toplevel))
                  ((file-readable-p file)))
        (with-temp-buffer
          (insert-file-contents file)
          (goto-char (point-min))
          (when (re-search-forward "^args = \\[\\(.*--scopes=.*\\)\\]$" nil t)
            (let ((line-end (match-end 0))
                  types scopes)
              (goto-char (match-beginning 1))
              (while (re-search-forward "\"\\([^\"]+\\)\"" line-end t)
                (let ((element (match-string 1)))
                  (cond ((string-prefix-p "--scopes=" element)
                         (setq scopes
                               (split-string
                                (substring element (length "--scopes="))
                                "," t)))
                        ((not (string-prefix-p "-" element))
                         (push element types)))))
              (cons (nreverse types) scopes))))))

    (defun fr/git-commit--get-prek ()
      "Return cached prek.toml data, reading it on first use."
      (if (not (eq fr/git-commit--prek 'unspecified))
          fr/git-commit--prek
        (setq fr/git-commit--prek (fr/git-commit--read-prek))))

    (defun fr/git-commit--types ()
      "Return commit types from prek.toml or `fr/git-commit-types'."
      (or (car (fr/git-commit--get-prek))
          fr/git-commit-types))

    (defun fr/git-commit--history-scopes ()
      "Return scopes used in the repository history."
      (when-let* ((toplevel (fr/git-commit--get-toplevel)))
        (let ((default-directory toplevel)
              scopes)
          (dolist (subject (magit-git-lines
                            "log" "--pretty=format:%s"
                            (format "-n%d" fr/git-commit-history-limit)))
            (unless (string-match-p "\\`\\(?:fixup\\|squash\\)! " subject)
              (when (string-match "\\`[[:alpha:]]+(\\([^)]*\\))" subject)
                (dolist (scope (split-string (match-string 1 subject)
                                             "," t "[ \t]+"))
                  (push (string-trim scope) scopes)))))
          (nreverse scopes))))

    (defun fr/git-commit--get-scopes ()
      "Return cached scopes, preferring prek.toml over history."
      (or fr/git-commit--scopes
          (setq fr/git-commit--scopes
                (or (cdr (fr/git-commit--get-prek))
                    (delete-dups (fr/git-commit--history-scopes))))))

    (defun fr/git-commit--annotate-type (type)
      "Return a short description of TYPE for completion."
      (when-let* ((description
                   (cdr (assoc type fr/git-commit-type-descriptions))))
        (concat " " (propertize description 'face 'completions-annotations))))

    (defun fr/git-commit-capf ()
      "Complete Conventional Commit types and scopes at point."
      (when (and (bound-and-true-p git-commit-mode)
                 (<= (point)
                     (save-excursion
                       (goto-char (point-min))
                       (line-end-position))))
        (let ((beg (line-beginning-position))
              (end (point))
              (case-fold-search nil))
          (save-excursion
            (goto-char beg)
            (cond
             ;; Type, before the scope parenthesis.
             ((and (looking-at "[a-z]*")
                   (= (match-end 0) end)
                   (or (> end beg)
                       (not (looking-at-p "[[:alpha:]]")))
                   (not (save-excursion (search-forward "(" end t))))
              (list beg end (fr/git-commit--types)
                    :annotation-function #'fr/git-commit--annotate-type))
             ;; Scope, inside the header parenthesis.
             ((and (search-forward "(" end t)
                   (string-match-p
                    "\\`[[:alpha:]]+\\'"
                    (buffer-substring-no-properties beg (1- (point))))
                   (not (save-excursion (search-forward ")" end t))))
              (let* ((open (1- (point)))
                     (comma (save-excursion
                              (goto-char end)
                              (search-backward "," open t))))
                (when (or fr/git-commit-multi-scope (not comma))
                  (let ((start (if comma (1+ comma) (1+ open))))
                    (save-excursion
                      (goto-char start)
                      (skip-chars-forward " \t" end)
                      (setq start (point)))
                    (list start end (fr/git-commit--get-scopes)))))))))))

    (defun fr/git-commit-setup ()
      "Add Conventional Commit completion to the current buffer."
      (add-hook 'completion-at-point-functions #'fr/git-commit-capf 0 t))

    (defun fr/git-commit--finalize ()
      "Drop dabbrev and enable auto completion after commit setup."
      (remove-hook 'completion-at-point-functions #'dabbrev-capf t)
      (remove-hook 'completion-at-point-functions #'cape-dabbrev t)
      (setq-local corfu-auto t)
      ;; `corfu-auto' is read when `corfu-mode' starts, so restart it.
      (when (bound-and-true-p corfu-mode)
        (corfu-mode -1)
        (corfu-mode +1)))

    (add-hook 'git-commit-setup-hook #'fr/git-commit-setup)
    (add-hook! 'git-commit-setup-hook :append #'fr/git-commit--finalize)))

(when (modulep! :tools magit)
  (after! magit
    (defface fr/magit-backtick-code
      '((t :inherit font-lock-constant-face))
      "Face for inline code in commit messages."
      :group 'magit-faces)

    (defun fr/magit--wash-backticks ()
      "Render `code` and `code' spans in the current buffer."
      (save-excursion
        (goto-char (point-min))
        (while (re-search-forward "`\\([^`'\n]+\\)['`]" nil t)
          (let ((beg (match-beginning 0))
                (end (match-end 0))
                (code-beg (match-beginning 1))
                (code-end (match-end 1)))
            ;; Leave runs of multiple backticks, such as code fences, alone.
            (unless (or (eq (char-before beg) ?`)
                        (eq (char-after end) ?`))
              (put-text-property code-beg code-end
                                 'font-lock-face 'fr/magit-backtick-code)
              (put-text-property beg code-beg
                                 'invisible 'fr/magit-backtick)
              (put-text-property code-end end
                                 'invisible 'fr/magit-backtick))))))

    (defun fr/magit--enable-backtick-invisibility ()
      "Enable hidden commit-message backticks in the current buffer."
      (add-to-invisibility-spec 'fr/magit-backtick))

    (add-hook! 'magit-mode-hook #'fr/magit--enable-backtick-invisibility)
    (add-hook! 'magit-log-wash-summary-hook :append #'fr/magit--wash-backticks)
    (add-hook! 'magit-revision-wash-message-hook :append #'fr/magit--wash-backticks)))

(when (modulep! :tools magit)
  (after! magit
    (defun fr/magit--file-sections (section)
      "Return all file sections below SECTION."
      (let ((sections (when (eq (oref section type) 'file)
                        (list section))))
        (dolist (child (oref section children))
          (setq sections (nconc sections (fr/magit--file-sections child))))
        sections))

    (defun fr/magit--generated-files (files)
      "Return FILES marked linguist-generated in the current repository."
      (when-let* ((toplevel (magit-toplevel))
                  (files (delete-dups files)))
        (let ((default-directory toplevel)
              generated)
          (with-temp-buffer
            ;; -z: path NUL attribute NUL value NUL, robust for odd file names.
            (apply #'magit-git-insert
                   "check-attr" "-z" "linguist-generated" "--" files)
            (let ((fields (split-string (buffer-string) "\0" t)))
              (while fields
                (let ((file (pop fields)))
                  (pop fields) ; attribute name
                  (when (equal (pop fields) "true")
                    (push file generated))))))
          generated)))

    (defun fr/magit--generated-face ()
      "Return the face for generated file markers.
Use the current Doom theme palette, falling back to plain orange."
      (list :inherit 'magit-diff-file-heading
            :foreground (or (doom-color 'orange) "orange")))

    (defun fr/magit--annotate-generated (section)
      "Mark SECTION as generated and hide its body."
      (when-let* ((content (oref section content)))
        (save-excursion
          (goto-char (1- content))
          (unless (search-backward "[generated]" (line-beginning-position) t)
            (let ((inhibit-read-only t)
                  (beg (point)))
              (insert " [generated]")
              ;; An overlay outranks the heading highlight overlay and
              ;; survives font-lock, which drops the text face property.
              (let ((overlay (make-overlay beg (point))))
                (overlay-put overlay 'face (fr/magit--generated-face))
                (overlay-put overlay 'priority 10)
                (overlay-put overlay 'evaporate t))))))
      (magit-section-hide section))

    (defun fr/magit-hide-generated-diffs ()
      "Hide and annotate diff sections of linguist-generated files."
      (when-let* ((sections (fr/magit--file-sections magit-root-section))
                  (files (delq nil (mapcar (lambda (section) (oref section value))
                                           sections)))
                  (generated (fr/magit--generated-files files)))
        (dolist (section sections)
          (when (member (oref section value) generated)
            (fr/magit--annotate-generated section)))))

    (add-hook! 'magit-refresh-buffer-hook #'fr/magit-hide-generated-diffs)))
