;;; config/fr-org.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :lang org)
  (setopt org-directory (expand-file-name "org" (xdg-user-dir "DOCUMENTS")))

  (setopt org-log-into-drawer t)
  (setopt org-log-done 'time)

  (setopt org-hide-emphasis-markers t)
  (setopt org-edit-src-persistent-message nil)

  (setopt org-startup-with-link-previews t)

  (setopt org-read-date-force-compatible-dates nil)

  (setopt org-table-shrunk-column-indicator "...")

  ;; BUG: The second format is displayed incorrectly.
  ;; For example:
  ;; SCHEDULED: <2025-09-26 Fri 02:00 PM-16:00>
  ;; The end time is shown in 24-hour format instead of using %I:%M %p.
  ;; (setopt org-display-custom-times t)
  ;; (setopt org-timestamp-custom-formats '("%Y-%m-%d %a" . "%Y-%m-%d %a %I:%M %p"))

  ;; Doom opens agenda buffers with `org-inhibit-startup' and restarts them
  ;; with `org-inhibit-startup-visibility-stuff' when agenda already moved
  ;; point, so startup folding does not hide the visited entry. That also
  ;; leaves PROPERTIES/LOGBOOK drawers unfolded, so reapply startup visibility.
  ;; Doom sets `org-startup-folded' to nil: this only hides drawers and blocks,
  ;; while respecting per-file startup settings and VISIBILITY properties.
  (defun fr/org-apply-startup-visibility ()
    "Apply Org startup visibility after mode initialization and agenda restarts."
    (when (eq major-mode 'org-mode)
      (org-cycle-set-startup-visibility)))

  (add-hook! org-mode #'fr/org-apply-startup-visibility)

  ;; QoL
  (defun fr/org-done-at-time (time)
    "Mark the current Org entry DONE at TIME."
    (interactive
     (list
      (let ((org-read-date-prefer-future nil))
        (org-read-date t t nil "Done at: " (org-current-effective-time)))))
    (let ((orig-auto-repeat (symbol-function #'org-auto-repeat-maybe))
          (orig-float-time (symbol-function #'float-time)))
      (cl-letf (((symbol-function #'org-current-effective-time)
                 (lambda (&rest _) time))
                ;; Auto-repeat reads `org-today' and `float-time' directly
                ;; rather than `org-current-effective-time'.
                ((symbol-function #'org-auto-repeat-maybe)
                 (lambda (done-word)
                   (cl-letf (((symbol-function #'org-today)
                              (lambda (&rest _) (time-to-days time)))
                             ((symbol-function #'float-time)
                              (lambda (&optional arg)
                                (funcall orig-float-time (or arg time)))))
                     (funcall orig-auto-repeat done-word)))))
        (if (derived-mode-p 'org-agenda-mode)
            (org-agenda-todo 'done)
          (org-todo 'done)))))

  (defun fr/org-emphasize-dwim (char)
    "Toggle org emphasis CHAR on word or selected region.
If a region is active, emphasize it, else emphasize the word at point."
    (interactive "cEmphasis char: ")
    (if (use-region-p)
        (org-emphasize char)
      (save-excursion
        (let ((bounds (bounds-of-thing-at-point 'symbol)))
          (when bounds
            (goto-char (car bounds))
            (set-mark (cdr bounds))
            (org-emphasize char)
            (deactivate-mark))))))

  (defun fr/org-emphasize-key (char)
    "Return an interactive command that emphasizes at point with CHAR.
CHAR is passed to `fr/org-emphasize-dwim' (e.g. ?* for bold, ?/ for italic)."
    (lambda () (interactive) (fr/org-emphasize-dwim char)))

  ;; QoL
  (defun fr/org-insert-link-dwim (&optional arg)
    "If region is active use it, otherwise mark the symbol at point (if any), then call `org-insert-link'."
    (interactive "P")
    (cond
     ((use-region-p)
      (org-insert-link))
     ((let ((bounds (bounds-of-thing-at-point 'symbol)))
        (when bounds
          (goto-char (car bounds))
          (set-mark (cdr bounds))
          (if arg
              (call-interactively #'org-insert-link)
            (org-insert-link))
          (deactivate-mark)
          t)))
     (t
      (call-interactively #'org-insert-link))))

  (defun fr/org-yank-and-remove-link ()
    "Copy the Org link at point, then remove it, leaving the description."
    (interactive)
    (+org/yank-link)
    (+org/remove-link))

  (defvar fr/org-src-window-setup 'current-window
    "Window setup used when editing Org source blocks.
The dynamic popup command binds this to `other-window'.")

  ;; `org-edit-special' delegates source blocks to `org-edit-src-code', so this
  ;; advice also covers source editing started from snippets.
  (after! org-src
    (defadvice! fr/org-edit-src-code-window-setup-a (fn &rest args)
      :around #'org-edit-src-code
      (let* ((window-setup fr/org-src-window-setup)
             (org-src-window-setup window-setup)
             (display-buffer-overriding-action
              (if (eq window-setup 'current-window)
                  '((display-buffer-same-window))
                display-buffer-overriding-action)))
        (prog1
            (apply fn args)
          ;; `org-edit-src-exit' reads the buffer-local value when restoring
          ;; the window layout.
          (when (bound-and-true-p org-src-mode)
            (setq-local org-src-window-setup window-setup))))))

  (defun fr/org-edit-special-dynamic (&optional arg)
    "Edit the Org element at point, using a dynamic popup for source blocks.
With prefix ARG, pass it to `org-edit-special'."
    (interactive "P")
    (let ((fr/org-src-window-setup 'other-window))
      (org-edit-special arg)))

  (map! :map org-mode-map
        :after org
        :localleader
        "n" #'org-add-note
        "v" #'org-insert-structure-template
        "B" #'org-babel-tangle
        "D" #'org-insert-drawer
        "E" #'org-export-dispatch
        :desc "Edit source in popup" "\"" #'fr/org-edit-special-dynamic
        (:prefix "d"
                 :desc "Done at time" "D" #'fr/org-done-at-time)
        (:prefix "l"
                 "d" #'fr/org-yank-and-remove-link
                 "l" #'fr/org-insert-link-dwim)
        (:prefix "b"
                 (:prefix "t"
                          "w" #'org-table-toggle-column-width))
        (:prefix ("e" . "emphasize")
         :desc "Bold"          "b" (fr/org-emphasize-key ?*)
         :desc "Italic"        "i" (fr/org-emphasize-key ?\/)
         :desc "Underline"     "u" (fr/org-emphasize-key ?_)
         :desc "Strike-through" "s" (fr/org-emphasize-key ?\+)
         :desc "Verbatim"      "v" (fr/org-emphasize-key ?=)
         :desc "Code"          "c" (fr/org-emphasize-key ?~)))

  (map! :map telega-chat-mode-map
        :when (modulep! :app telega)
        :localleader
        (:prefix ("l" . "links")
                 "c" #'org-cliplink
                 "l" #'fr/org-insert-link-dwim)
        (:prefix ("e" . "emphasize")
         :desc "Bold"          "b" (fr/org-emphasize-key ?*)
         :desc "Italic"        "i" (fr/org-emphasize-key ?\/)
         :desc "Underline"     "u" (fr/org-emphasize-key ?_)
         :desc "Strike-through" "s" (fr/org-emphasize-key ?\+)
         :desc "Verbatim"      "v" (fr/org-emphasize-key ?=)
         :desc "Code"          "c" (fr/org-emphasize-key ?~)))

  (map! :map org-agenda-mode-map
        "<mouse-8>" #'org-agenda-earlier
        "<mouse-9>" #'org-agenda-later
        (:localleader
         "s" #'org-save-all-org-buffers
         "l" #'org-agenda-open-link
         (:prefix "d"
                  :desc "Done at time" "D" #'fr/org-done-at-time))))

(when (modulep! :lang org)
  (after! org
    (setq org-archive-tag "archive")
    (setq org-element-archive-tag "archive")
    (add-to-list 'org-default-properties "CREATED")

    (require 'searchengines)
    (dolist (pair '(("codeberg"   . "https://codeberg.org/%s")
                    ("sourcehut"  . "https://git.sr.ht/~%s")
                    ("gitlab"     . "https://gitlab.com/%s")))
      (add-to-list 'org-link-abbrev-alist pair t))

    (set-popup-rule! "^\\*Org Src"
      :actions '(fr/+popup-display-dynamic-side) :height .5 :width .5 :ttl 0 :quit nil :select t :modeline t)

    (with-no-warnings
      (custom-declare-face '+org-todo-next
                           '((t (:inherit (bold font-lock-variable-name-face org-todo)))) ""))

    (setopt org-todo-keywords
            '((sequence
               "NEXT(n)"                  ; Next Action
               "TODO(t)"                  ; Someday/Maybe
               "PROJ(p)"                  ; Project
               "WAIT(w)"                  ; Waiting for
               "LOOP(l)"                  ; Recurring
               "STRT(s)"                  ; Active/In Progress
               "HOLD(h)"                  ; On Hold
               "|"
               "DONE(d)")                 ; Completed
              (sequence
               "[ ](T)"                   ; Action
               "[-](S)"                   ; Active/In Progress
               "[?](W)"                   ; On Hold
               "|"
               "[X](D)")                  ; Completed
              (sequence
               "|"
               "OKAY(O)"
               "YES(Y)"
               "NO(N)"))
            org-todo-keyword-faces
            '(("NEXT" . +org-todo-next)
              ("PROJ" . +org-todo-project)
              ("WAIT" . +org-todo-onhold)
              ("STRT" . +org-todo-active)
              ("HOLD" . +org-todo-onhold)
              ("[-]"  . +org-todo-active)
              ("[?]"  . +org-todo-onhold)
              ("NO"   . +org-todo-cancel)))

    (setopt org-todo-repeat-to-state "LOOP")

    (defvar +org-capture-inbox-file "inbox.org"
      "Default target for all entries.")

    (defvar +org-capture-metrics-file "metrics.org"
      "Default target for metrics entries.")

    (when (modulep! :email mu4e)
      (setq +org-capture-emails-file
            (expand-file-name "next.org"
                              (car (last org-agenda-files)))))

    (setopt org-capture-templates
            `(("t" "Task" entry
               (file+headline ,(expand-file-name +org-capture-inbox-file org-directory) "Tasks")
               "* TODO [#B] %?\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :prepend t
               :empty-lines 1)
              ("m" "Metrics")
              ("mw" "Weight" table-line
               (file+headline ,(expand-file-name +org-capture-metrics-file org-directory) "Weight")
               "| %U | %^{Weight} kg | %^{Note} |"
               :prepend t
               :kill-buffer t)))

    (setopt org-refile-targets '((org-agenda-files :maxlevel . 6)))

    (defun fr/org--dwim-at-toc-heading-p (context)
      "Return non-nil if CONTEXT is a toc-org heading."
      (and (fboundp 'toc-org-insert-toc)
           (bound-and-true-p toc-org-toc-org-regexp)
           (save-excursion
             (goto-char (org-element-property :begin context))
             (string-match-p toc-org-toc-org-regexp
                             (buffer-substring-no-properties
                              (line-beginning-position)
                              (line-end-position))))))))

(setopt org-attach-auto-tag nil) ; Don't do it!

(when (modulep! :lang org +dragndrop)
  (after! org-download
    (setopt org-download-edit-cmd
        (concat (expand-file-name "~/.local/libexec/org-download-edit-satty") " %s"))

    (defun fr/org-download-screenshot-method (file)
      "Capture a screen region to FILE with grimblast."
      (when (file-exists-p file)
        (delete-file file))
      (call-process "grimblast" nil nil nil "save" "area" file))

    (setopt org-download-screenshot-method
            #'fr/org-download-screenshot-method)

    (defadvice! fr/org-download-edit-a ()
      "Open the image at point, resolving attachment and download links."
      :override #'org-download-edit
      (interactive)
      (let ((context (org-element-context)))
        (unless (eq (car-safe context) 'link)
          (user-error "Not on a link"))
        (let* ((type (org-element-property :type context))
               (path (url-unhex-string (org-element-property :path context)))
               (file (pcase type
                       ("attachment" (org-attach-expand path))
                       ("download"
                        (expand-file-name
                         path (or org-download-image-dir org-attach-id-dir ".")))
                       (_ path))))
          (start-process-shell-command
           "org-download-edit" "org-download-edit"
           (format org-download-edit-cmd
                   (shell-quote-wildcard-pattern file))))))))

(when (modulep! :lang org)
  (after! org
    (add-to-list 'org-modules 'ol-man))) ; Enable support for man pages

(when (modulep! :lang org)
  (after! org
    (add-to-list 'org-modules 'org-habit)

    (setq +org-habit-graph-padding 1)
    (setq +org-habit-graph-window-ratio 0.25)))

(when (modulep! :lang org)
  (after! org
    (add-to-list 'org-modules 'org-checklist)))

(use-package! org-expose-emphasis-markers
  :hook (org-mode . org-expose-emphasis-markers-mode))

(use-package! corg
  :hook (org-mode . corg-setup))

(defun fr/corg--completion-context-p ()
  "Return non-nil when point is in a context handled by corg."
  (and (derived-mode-p 'org-mode)
       (let ((line (buffer-substring-no-properties
                    (line-beginning-position)
                    (line-end-position))))
         (or
          ;; Source, dynamic and call block headers.
          (let ((case-fold-search t))
            (string-match-p
             (rx line-start
                 (* blank)
                 "#+"
                 (or "begin_src" "begin:" "call:")
                 (or blank line-end))
             line))
          ;; Noweb references and their arguments inside source blocks.
          (and (org-in-src-block-p t)
               (let ((line-start (line-beginning-position))
                     (noweb-start
                      (regexp-quote org-babel-noweb-wrap-start)))
                 (or
                  (looking-back
                   (concat noweb-start (rx (* (any alnum "_-"))))
                   line-start)
                  (looking-back
                   (concat noweb-start
                           (rx (+ (any alnum "_-"))
                               (opt "[" (* (not "]")) "]")
                               "("
                               (* (not ")"))))
                   line-start))))))))

;; `corfu-auto' is only consulted when `corfu-mode' starts, so suppress
;; the deferred auto completion directly in corg contexts.
(after! corfu-auto
  (defadvice! fr/corfu-auto-skip-corg-context-a (fn &rest args)
    :around #'corfu-auto--complete-deferred
    (unless (fr/corg--completion-context-p)
      (apply fn args))))
