;;; fr-org.el -*- lexical-binding: t; -*-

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
               "DONE(d)"                  ; Completed
               )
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
                              (line-end-position))))))

    ))

(when (modulep! :lang org)
  (setopt org-agenda-files (list (expand-file-name "agenda" org-directory)))
  (setopt org-agenda-timegrid-use-ampm t)
  (setopt org-agenda-restore-windows-after-quit t)
  (setopt org-agenda-dim-blocked-tasks 'invisible)
  (setopt org-tag-alist
          '((:startgrouptag)
            ("🏡 Place")
            (:grouptags)
            ("@home" . ?H)
            ("@gym" . ?G)
            ("@garage" . ?B)
            ("@street" . ?S)
            ("@shop" . ?M)
            ("@hospital" . ?L)
            (:endgrouptag)

            (:startgrouptag)
            ("💻 Device")
            (:grouptags)
            ("@computer" . ?C)
            ("@phone" . ?P)
            (:endgrouptag)

            (:startgroup)
            ("🕐 Difficulty")
            ("@easy" . ?E)
            (:endgroup)

            (:startgroup)
            ("🏷️ Type")
            ("@tech" . ?T)
            ("@art" . ?A)
            ("@sport" . ?s)
            ("@growth" . ?g)
            (:endgroup)

            (:startgroup)
            ("🏃 Activity")
            ("@research" . ?r)
            ("@management" . ?m)
            ("@drawing" . ?d)
            ("@workout" . ?w)
            ("@writing" . ?t)
            ("@programming" . ?p)
            ("@system" . ?a)
            ("@errands" . ?e)
            (:endgroup)))

  (defun fr/org-skip-subtree-if-priority (priority)
    "Skip an agenda subtree if it has a priority of PRIORITY.

PRIORITY may be one of the characters ?A, ?B, or ?C."
    (let ((subtree-end (save-excursion (org-end-of-subtree t)))
          (pri-value (* 1000 (- org-lowest-priority priority)))
          (pri-current (org-get-priority (thing-at-point 'line t))))
      (if (= pri-value pri-current)
          subtree-end
        nil)))

  (defun fr/org-skip-subtree-if-habit ()
    "Skip an agenda entry if it has a STYLE property equal to \"habit\"."
    (let ((subtree-end (save-excursion (org-end-of-subtree t))))
      (if (string= (org-entry-get nil "STYLE") "habit")
          subtree-end
        nil)))

  (setopt org-agenda-custom-commands
          '(("g" "GTD Agenda"
             ((agenda ""
                      ((org-agenda-span 3)
                       (org-agenda-start-day "+0d")
                       (org-deadline-warning-days 7)))
              (tags-todo "+@easy"
                         ((org-agenda-overriding-header "Easy Tasks")
                          (org-agenda-skip-function '(or (fr/org-skip-subtree-if-habit)
                                                         (org-agenda-skip-entry-if 'todo '("PROJ" "WAIT" "DONE"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Someday/Maybe Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Someday/Maybe Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Someday/Maybe Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo ".*"
                         ((org-agenda-files (list (expand-file-name "inbox.org" org-directory)))
                          (org-agenda-overriding-header "Unprocessed Inbox Tasks")))
              (tags-todo "-{.*}"
                         ((org-agenda-overriding-header "Untagged Tasks")))))
            ("d" "Daily Agenda"
             ((agenda ""
                      ((org-agenda-span 3)
                       (org-agenda-start-day "+0d")
                       (org-deadline-warning-days 1)))
              (tags-todo "+@easy"
                         ((org-agenda-overriding-header "Easy Tasks")
                          (org-agenda-skip-function '(or (fr/org-skip-subtree-if-habit)
                                                         (org-agenda-skip-entry-if 'todo '("PROJ" "WAIT" "DONE"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))))
            ("w" "Weekly Agenda"
             ((agenda ""
                      ((org-agenda-span 'week)
                       (org-agenda-start-day "+0d")
                       (org-deadline-warning-days 7)))))
            ("r" "Weekly Review"
             ((agenda ""
                      ((org-agenda-overriding-header "Completed Tasks")
                       (org-agenda-start-with-log-mode t)
                       (org-agenda-skip-function '(org-agenda-skip-entry-if 'nottodo 'done))
                       (org-agenda-span 'week)))
              (agenda ""
                      ((org-agenda-overriding-header "Unfinished Scheduled Tasks")
                       (org-agenda-start-with-log-mode t)
                       (org-agenda-skip-function '(or (fr/org-skip-subtree-if-habit)
                                                      (org-agenda-skip-entry-if 'todo 'done)))
                       (org-agenda-span 'week)))))))

  (advice-add #'org-priority-up :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-priority-down :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-deadline :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-schedule :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-store-log-note :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-todo :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-refile :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-capture-finalize :after (fr/ignore-args #'org-agenda-redo-all))
  (advice-add #'org-agenda-redo :around #'doom-shut-up-a)

  ;; Agenda lines store markers into agenda file buffers. Killing those
  ;; buffers (e.g. `kill-current-buffer') leaves dead markers, which makes
  ;; `org-agenda-goto' fail with (wrong-type-argument number-or-marker-p nil).
  ;; Rebuild the agenda lazily when a command tries to use a dead marker.
  (defun fr/org-agenda--stale-marker-p ()
    "Return non-nil if the agenda entry at point has a dead marker."
    (let ((marker (org-get-at-bol 'org-marker)))
      (and (markerp marker)
           (null (marker-buffer marker)))))

  (defun fr/org-agenda-refresh-stale-marker-a (fn &rest args)
    "Refresh stale agenda markers before calling FN with ARGS."
    (when (and (derived-mode-p 'org-agenda-mode)
               (fr/org-agenda--stale-marker-p))
      (org-agenda-redo))
    (apply fn args))

  (dolist (cmd '(org-agenda-goto org-agenda-switch-to))
    (advice-add cmd :around #'fr/org-agenda-refresh-stale-marker-a))

  (dolist (hook '(org-after-tags-change-hook
                  org-after-refile-insert-hook
                  org-after-todo-state-change-hook
                  org-capture-after-finalize-hook))
    (add-hook hook #'org-save-all-org-buffers))

  (defun fr/org-agenda-delete-empty-blocks ()
    "Remove empty agenda blocks.
A block is identified as empty if there are fewer than
2 non-empty, visible lines in the block (excluding the line
with `org-agenda-block-separator' characters)."
    (when org-agenda-compact-blocks
      (user-error "Cannot delete empty compact blocks"))
    (setq buffer-read-only nil)
    (save-excursion
      (goto-char (point-min))
      (let* ((blank-line-re "^\\s-*$")
             (content-line-count
              ;; Initial value: the first row is counted if it is not empty and visible
              (if (and (not (looking-at-p blank-line-re))
                       (not (invisible-p (point))))
                  1
                0))
             (start-pos (point))
             (block-re (format "%c\\{10,\\}" org-agenda-block-separator)))
        (while (and (not (eobp)) (forward-line))
          (cond
           ((looking-at-p block-re)
            ;; Complete the previous block if it is empty
            (when (< content-line-count 2)
              (delete-region start-pos (1+ (point-at-bol))))
            (setq start-pos (point))
            (forward-line)
            ;; Resetting the counter for a new block, taking into account visibility
            (setq content-line-count
                  (if (and (not (looking-at-p blank-line-re))
                           (not (invisible-p (point))))
                      1
                    0)))
           ((not (looking-at-p blank-line-re))
            ;; Increment the counter only for visible non-empty lines
            (unless (invisible-p (point))
              (setq content-line-count (1+ content-line-count))))))
        ;; Processing the last block
        (when (< content-line-count 2)
          (delete-region start-pos (point-max)))
        (goto-char (point-min))
        ;; Removing a possible separator at the beginning of the buffer
        (when (looking-at-p block-re)
          (delete-region (point) (1+ (point-at-eol))))))
    (setq buffer-read-only t))

  (add-hook 'org-agenda-finalize-hook #'fr/org-agenda-delete-empty-blocks)

  (defun fr/org-agenda-redo-after-frame-delayed ()
    "Redraw *Org Agenda* with a short delay after frame creation."
    (run-with-idle-timer 0.1 nil
                         (lambda ()
                           (when (get-buffer-window "*Org Agenda*" (selected-frame))
                             (with-current-buffer "*Org Agenda*"
                               (org-agenda-redo))))))

  (add-hook 'server-after-make-frame-hook #'fr/org-agenda-redo-after-frame-delayed)

  (map! :leader
        (:prefix "o"
         (:prefix "a"
          :desc "GTD Agenda" "g" (lambda () (interactive) (org-agenda nil "g"))
          :desc "Daily Agenda" "d" (lambda () (interactive) (org-agenda nil "d"))
          :desc "Weekly Agenda" "w" (lambda () (interactive) (org-agenda nil "w"))
          :desc "Weekly Review" "r" (lambda () (interactive) (org-agenda nil "r"))))))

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

(when (modulep! :lang org +roam)
  (after! org-roam
    (setopt org-roam-directory (expand-file-name "roam" org-directory))
    (setopt org-roam-dailies-directory "journal")
    (add-to-list 'org-agenda-files (expand-file-name org-roam-dailies-directory org-roam-directory))

    (dolist (prop '("ROAM_ALIASES" "ROAM_REFS" "ROAM_EXCLUDE"))
      (add-to-list 'org-default-properties prop))

    (setopt org-roam-capture-templates
            '(("d" "default" plain
               "%?"
               :target (file+head "%<%Y%m%d%H%M%S>-${slug}.org"
                                  "#+title: ${title}\n")
               :unnarrowed t)))

    (setopt org-roam-dailies-capture-templates
            '(("n" "Note" entry
               "* %?\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :target (file+head "%<%Y-%m-%d>.org"
                                  "#+title: %<%Y-%m-%d>\n\n")
               :empty-lines 1)
              ("s" "Scheduled Task" entry
               "* NEXT [#B] %?\nSCHEDULED: %t\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :target (file+head "%<%Y-%m-%d>.org"
                                  "#+title: %<%Y-%m-%d>\n\n")
               :empty-lines 1)
              ("d" "Deadline Task" entry
               "* NEXT [#B] %?\nDEADLINE: %t\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :target (file+head "%<%Y-%m-%d>.org"
                                  "#+title: %<%Y-%m-%d>\n\n")
               :empty-lines 1)))

    ;; INFO: Can go to dailies directly
    ;; https://github.com/org-roam/org-roam/issues/2134
    ;; https://github.com/org-roam/org-roam/pull/2141#issuecomment-3021291947 - Thanks!
    (defadvice! fr/org-roam-dailies--capture-goto-quick (fn time &optional goto keys)
      "Skip prompt for capture template with dailies goto functions."
      :around #'org-roam-dailies--capture
      (apply fn time goto
             (if goto
                 (list (car (car org-roam-dailies-capture-templates)))
               (list keys))))

    ;; INFO: QoL dwim for words
    ;; https://github.com/org-roam/org-roam/pull/2588
    (cl-defun fr/org-roam-node-insert (&optional filter-fn &key templates info)
      "Find an Org-roam node and insert (where the point is) an \"id:\" link to it.
If a region is active the link is put around the region text.
If a word is at point the link is put around that word.
Otherwise the link is inserted with the node's formatted title as description.
FILTER-FN is a function to filter out nodes: it takes an `org-roam-node',
and when nil is returned the node will be filtered out.
The TEMPLATES, if provided, override the list of capture templates (see
`org-roam-capture-'.)
The INFO, if provided, is passed to the underlying `org-roam-capture-'."
      (interactive)
      (unwind-protect
          ;; Group functions together to avoid inconsistent state on quit
          (atomic-change-group
            (let* (beg
                   end
                   (region-text
                    (cond
                     ((region-active-p)
                      (setq beg (set-marker (make-marker) (region-beginning)))
                      (setq end (set-marker (make-marker) (region-end)))
                      (org-link-display-format (buffer-substring-no-properties beg end)))
                     ((thing-at-point 'symbol)
                      (let ((bounds (bounds-of-thing-at-point 'symbol)))
                        (setq beg (set-marker (make-marker) (car bounds)))
                        (setq end (set-marker (make-marker) (cdr bounds)))
                        (org-link-display-format (buffer-substring-no-properties beg end))))))
                   (node (org-roam-node-read region-text filter-fn))
                   (description (or region-text
                                    (org-roam-node-formatted node))))
              (if (org-roam-node-id node)
                  (progn
                    (when region-text
                      (delete-region beg end)
                      (set-marker beg nil)
                      (set-marker end nil))
                    (let ((id (org-roam-node-id node)))
                      (insert (org-link-make-string
                               (concat "id:" id)
                               description))
                      (run-hook-with-args 'org-roam-post-node-insert-hook
                                          id
                                          description)))
                (org-roam-capture-
                 :node node
                 :info info
                 :templates templates
                 :props (append
                         (when (and beg end)
                           (list :region (cons beg end)))
                         (list :link-description description
                               :finalize 'insert-link))))))
        (deactivate-mark)))

    (advice-add #'org-roam-node-insert :override #'fr/org-roam-node-insert)

    (advice-add #'org-roam-tag-remove :after (fr/ignore-args #'org-save-all-org-buffers))
    (advice-add #'org-roam-tag-add :after (fr/ignore-args #'org-save-all-org-buffers))))

(use-package! org-mem
  :when (modulep! :lang org +mem)
  :after org
  :config
  (setopt org-roam-db-update-on-save nil)
  (setopt org-mem-roamy-do-overwrite-real-db t)
  (org-mem-roamy-db-mode t)

  ;; Disable Doom's additional syncs from `+org-init-roam-h'
  (after! org-roam
    (setopt org-mem-watch-dirs (list org-roam-directory))
    (org-roam-db-autosync-disable)

    (undefadvice! +org-roam-try-init-db-a (&rest _)
      :before #'org-roam-db-query)))

(when (and (modulep! :lang org +roam)
           (modulep! :lang org +mem))
  (map! :leader
        (:prefix "n"
         (:prefix "r"
          "s" nil))))

(use-package! websocket
  :after org-roam)

(use-package! org-roam-ui
  :after org-roam
  :config
  (setopt org-roam-ui-sync-theme t)
  (setopt org-roam-ui-follow t)
  (setopt org-roam-ui-update-on-save t)
  (setopt org-roam-ui-open-on-start t))

(use-package! consult-org-roam
  :when (and (modulep! :lang org +roam)
             (modulep! :completion vertico))
  :after org-roam
  :config
  (consult-org-roam-mode 1)

  (when (executable-find "rg")
    (setopt consult-org-roam-grep-func #'consult-ripgrep))

  (map! :leader
        :prefix "n"
        (:prefix "r"
         :desc "Search roam" "s" #'consult-org-roam-search
         :desc "Find backlinks" "b" #'consult-org-roam-backlinks
         :desc "Find forward-links" "B" #'consult-org-roam-forward-links
         :desc "Sync database" "S" #'org-roam-db-sync)))

(use-package! org-super-agenda
  :when (modulep! :lang org +super)
  :hook (org-agenda-mode . org-super-agenda-mode))

(use-package! org-edna
  :when (modulep! :lang org)
  :after org
  :hook (doom-after-init . org-edna-mode)
  :config
  (dolist (prop '("TRIGGER" "BLOCKER"))
    (add-to-list 'org-default-properties prop)))

(use-package! org-contacts
  :when (modulep! :lang org +contacts)
  :after org
  :custom
  (org-contacts-files (list (file-name-concat org-directory "contacts.org")))
  :config
  (setopt org-capture-templates
          (append org-capture-templates
                  `(("c" "Contacts" entry
                     (file ,(car org-contacts-files))
                     "* %(org-contacts-template-name)
:PROPERTIES:
:EMAIL: %(org-contacts-template-email)
:PHONE: %^{Phone}
:NICKNAME: %^{Nickname}
:BIO: %^{Bio}
:ADDRESS: %^{Address}
:BIRTHDAY: %^{Birthday}u
:END:"))))

  (when (modulep! :email mu4e)
    (after! mu4e
      (setq mu4e-org-contacts-file (car org-contacts-files))
      (add-to-list 'mu4e-headers-actions
                   '("org-contact-add" . mu4e-action-add-org-contact) t)
      (add-to-list 'mu4e-view-actions
                   '("org-contact-add" . mu4e-action-add-org-contact) t)))

  ;; Reduce count results for vertico
  (advice-add 'org-contacts :around
              (lambda (orig &rest args)
                (let ((vertico-count 5))
                  (apply orig args))))

  ;; Reset cache
  (advice-add 'org-contacts :before #'org-contacts--candidates-cache-reset)

  ;; Unnecessary variable
  (makunbound 'org-contacts-ahead-space-padding)

  ;; INFO: Corrected the work and improved it
  (defadvice! fr/org-contacts--candidate (headline)
    "Return candidate string from Org HEADLINE epom element node."
    :override #'org-contacts--candidate
    (let* ((org-contacts-icon-size 32)
           (contact-name (org-element-property :raw-value headline))
           (tags (let ((pos (org-element-property :begin headline)))
                   (org-with-point-at pos
                     (split-string (or (org-entry-get nil "ALLTAGS") "") ":" t))))
           (properties (org-entry-properties headline 'standard))
           ;; avatar
           (avatar-image-path
            (when-let* ((avatar-value (org-entry-get headline "AVATAR"))
                        (avatar-link-path (cond
                                           ((or (string-match org-link-bracket-re avatar-value)
                                                (string-match org-link-any-re avatar-value))
                                            (when-let* ((link-internal (or (match-string 1 avatar-value) (match-string 2 avatar-value)))
                                                        (_ (and (or (string-prefix-p "file:" link-internal)
                                                                    (string-prefix-p "attachment:" link-internal))
                                                                (seq-some
                                                                 (lambda (ext) (string-suffix-p ext link-internal))
                                                                 image-file-name-extensions))))
                                              (when (string-match "\\([file\\|attachment]\\):\\(.*\\)" link-internal)
                                                (match-string 2 link-internal))))
                                           ((string-match org-link-plain-re avatar-value)
                                            (match-string 2 avatar-value))
                                           ((string-match (concat (regexp-opt image-file-name-extensions) (rx line-end)) avatar-value)
                                            (match-string 0 avatar-value))))
                        (avatar-absolute-path (file-name-concat
                                               (or org-contacts-directory
                                                   (expand-file-name (file-name-directory (car org-contacts-files))))
                                               avatar-link-path))
                        (_ (org-file-image-p avatar-absolute-path))
                        (_ (file-exists-p avatar-absolute-path)))
              avatar-absolute-path))
           ;; Helper lambda for standard fields
           (field (lambda (prop label face)
                    (let ((val (org-entry-get headline prop)))
                      (when (and val (not (string-empty-p val)))
                        (concat (propertize (concat label ": ") 'face '(:foreground "SlateGray4" :height 90))
                                (propertize val 'face face))))))
           (nickname (funcall field org-contacts-nickname-property "nick"
                              '(:slant italic :foreground "DarkOliveGreen1")))
           (email (funcall field org-contacts-email-property "email"
                           '(:foreground "MediumPurple3")))
           (phone (funcall field "PHONE" "phone" '(:foreground "LightBlue")))
           (address (funcall field "ADDRESS" "address" '(:foreground "LightGreen")))
           (birthday (funcall field "BIRTHDAY" "birthday" '(:foreground "LightGoldenrod")))
           ;; Bio needs string-fill
           (bio (let ((val (org-entry-get headline "Bio")))
                  (when (and val (not (string-empty-p val)))
                    (concat (propertize "bio: " 'face '(:foreground "SlateGray4" :height 90))
                            (propertize (string-fill val
                                                     (or fill-column (abs org-tags-column) (- (window-width) 15)))
                                        'face '(:height 95))))))
           (info-parts (delq nil (list email phone address birthday bio)))
           (info (if info-parts (concat "\n" (mapconcat #'identity info-parts "\n")) "")))
      ;; Check if headline is a contact
      (when (seq-intersection org-contacts-identity-properties-list (mapcar 'car properties))
        (propertize
         (concat
          (if avatar-image-path
              (propertize " " 'display (create-image avatar-image-path nil nil
                                                     :ascent 30
                                                     :width org-contacts-icon-size))
            "")
          (propertize contact-name 'face '(:inherit org-level-1))
          (or (when nickname (concat " (" nickname ")")) "")
          (or (when tags (concat " " (propertize (concat "[" (string-join tags ":") "]")
                                                 'face '(:inherit org-tag)))) ""))
         'contact-name contact-name
         'annotation info)))))

(when (modulep! :lang org +contacts)
  (map! :leader
        (:prefix "o"
         :desc "Contacts" "c" #'org-contacts)))

(when (modulep! :app calendar)
  (defcustom fr/calfw-skip-habits t
    "When non-nil, skip habit tasks in calfw calendar view."
    :type 'boolean
    :group 'calfw-org)

  (defun fr/calfw-advice-skip-habits (orig-fun &rest args)
    "Advice to skip habit tasks in calfw calendar view."
    (if fr/calfw-skip-habits
        (let ((org-agenda-skip-function
               '(org-agenda-skip-entry-if 'regexp ":STYLE:.*habit")))
          (apply orig-fun args))
      (apply orig-fun args)))

  (after! calfw-org
    (advice-add 'calfw-org--collect-schedules-period :around #'fr/calfw-advice-skip-habits))

  (map! :leader
        (:prefix "o"
         :desc "Calendar" "C" #'calfw-org-open-calendar)))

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
