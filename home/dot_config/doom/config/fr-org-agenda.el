;;; config/fr-org-agenda.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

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
