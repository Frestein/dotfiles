;;; config/fr-overrides.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-FileCopyrightText: 2014-2026 Henrik Lissner
;; SPDX-License-Identifier: GPL-3.0-or-later AND MIT
;; Generated from overrides.org - do not edit directly.

;; Adapted Doom Emacs functions; MIT license, see LICENSES/MIT.txt.

(when (modulep! :completion vertico)
  (when (modulep! :config default +bindings)
    ;; Adapted from doomemacs/doomemacs@20393c7 (MIT; see LICENSES/MIT.txt).
    (defadvice! fr/man-or-woman ()
      "Use `consult-man' at point when possible, falling back to `woman'."
      :override #'+default/man-or-woman
      (interactive)
      (if (and (not (featurep :system 'macos))
               (executable-find "man"))
          (if (fboundp #'consult-man)
              (consult-man (Man-default-man-entry))
            (call-interactively (or (command-remapping #'man) #'man)))
        (call-interactively #'woman)))
  ))

(when (modulep! :lang org)
  (after! org
    ;; Adapted from doomemacs/modules@68a8e81 (MIT; see LICENSES/MIT.txt).
    ;; TODO: Send this upstream to Doom: `+org/dwim-at-point' should use
    ;; `toc-org-toc-org-regexp' and `org-archive-tag' instead of hardcoded
    ;; "TOC"/"ARCHIVE" tags.
    (defadvice! fr/org-dwim-at-point (&optional arg)
      "Do-what-I-mean at point.

If on a:
- checkbox list item or todo heading: toggle it.
- citation: follow it
- headline: cycle ARCHIVE subtrees, toggle latex fragments and inline images in
  subtree; update statistics cookies/checkboxes and ToCs.
- clock: update its time.
- footnote reference: jump to the footnote's definition
- footnote definition: jump to the first reference of this footnote
- timestamp: open an agenda view for the time-stamp date/range at point.
- table-row or a TBLFM: recalculate the table's formulas
- table-cell: clear it and go into insert mode. If this is a formula cell,
  recaluclate it instead.
- babel-call: execute the source block
- statistics-cookie: update it.
- src block: execute it
- latex fragment: toggle it.
- link: follow it
- embedded Org-srs entry: update its review entry.
- otherwise, refresh all inline images in current tree."
      :override #'+org/dwim-at-point
      (interactive "P")
      (if (button-at (point))
          (call-interactively #'push-button)
        (let* ((context (org-element-context))
               (type (org-element-type context)))
          ;; skip over unimportant contexts
          (while (and context (memq type '(verbatim code bold italic underline strike-through subscript superscript)))
            (setq context (org-element-property :parent context)
                  type (org-element-type context)))
          (pcase type
            ((guard (and (modulep! :app srs)
                         (fboundp 'fr/org-srs-embed-entry-at-point-p)
                         (fr/org-srs-embed-entry-at-point-p)))
             (call-interactively #'org-srs-embed-dwim))

            ((or `citation `citation-reference)
             (org-cite-follow context arg))

            (`headline
             (cond ((memq (bound-and-true-p org-goto-map)
                          (current-active-maps))
                    (org-goto-ret))
                   ((fr/org--dwim-at-toc-heading-p context)
                    (toc-org-insert-toc)
                    (message "Updating table of contents"))
                   ((member org-archive-tag (org-get-tags))
                    (org-force-cycle-archived))
                   ((or (org-element-property :todo-type context)
                        (org-element-property :scheduled context))
                    (org-todo
                     (if (eq (org-element-property :todo-type context) 'done)
                         (or (car (+org-get-todo-keywords-for (org-element-property :todo-keyword context)))
                             'todo)
                       'done))))
             ;; Update any metadata or inline previews in this subtree
             (org-update-checkbox-count)
             (org-update-parent-todo-statistics)
             (when (fr/org--dwim-at-toc-heading-p context)
               (toc-org-insert-toc)
               (message "Updating table of contents"))
             (let* ((beg (if (org-before-first-heading-p)
                             (line-beginning-position)
                           (save-excursion (org-back-to-heading) (point))))
                    (end (if (org-before-first-heading-p)
                             (line-end-position)
                           (save-excursion (org-end-of-subtree) (point))))
                    (overlays (ignore-errors (overlays-in beg end)))
                    (latex-overlays
                     (cl-find-if (lambda (o) (eq (overlay-get o 'org-overlay-type) 'org-latex-overlay))
                                 overlays))
                    (image-overlays
                     (cl-find-if (lambda (o) (overlay-get o 'org-image-overlay))
                                 overlays)))
               (+org--toggle-inline-images-in-subtree beg end)
               (when (display-graphic-p)
                 (if (or image-overlays latex-overlays)
                     (org-clear-latex-preview beg end)
                   (org--latex-preview-region beg end)))))

            (`clock (org-clock-update-time-maybe))

            (`footnote-reference
             (org-footnote-goto-definition (org-element-property :label context)))

            (`footnote-definition
             (org-footnote-goto-previous-reference (org-element-property :label context)))

            ((or `planning `timestamp)
             (org-follow-timestamp-link))

            ((or `table `table-row)
             (if (org-at-TBLFM-p)
                 (org-table-calc-current-TBLFM)
               (ignore-errors
                 (save-excursion
                   (goto-char (org-element-property :contents-begin context))
                   (org-call-with-arg 'org-table-recalculate (or arg t))))))

            (`table-cell
             (org-table-blank-field)
             (org-table-recalculate arg)
             (when (and (string-empty-p (string-trim (org-table-get-field)))
                        (bound-and-true-p evil-local-mode))
               (evil-change-state 'insert)))

            (`babel-call
             (org-babel-lob-execute-maybe))

            (`statistics-cookie
             (save-excursion (org-update-statistics-cookies arg)))

            ((or `src-block `inline-src-block)
             (org-babel-execute-src-block arg))

            ((or `latex-fragment `latex-environment)
             (org-latex-preview arg))

            (`link
             (let* ((lineage (org-element-lineage context '(link) t))
                    (path (org-element-property :path lineage)))
               (if (and (not org-return-follows-link)
                        (or (null path) (image-supported-file-p path))
                        (functionp
                         (plist-get (cdr (assoc (org-element-property :type lineage)
                                                org-link-parameters))
                                    :preview)))
                   (+org--toggle-inline-images-in-subtree
                    (org-element-property :begin lineage)
                    (org-element-property :end lineage))
                 (org-open-at-point arg))))

            ((guard (org-element-property :checkbox (org-element-lineage context '(item) t)))
             (org-toggle-checkbox))

            (`paragraph
             (+org--toggle-inline-images-in-subtree))

            (_
             (if (or (org-in-regexp org-ts-regexp-both nil t)
                     (org-in-regexp org-tsr-regexp-both nil  t)
                     (org-in-regexp org-link-any-re nil t))
                 (call-interactively #'org-open-at-point)
               (+org--toggle-inline-images-in-subtree
                (org-element-property :begin context)
                (org-element-property :end context))))))))
  ))

(when (modulep! :email mu4e)
  (after! mu4e
    ;; Adding emails to the agenda.
    ;; Perfect for when you see an email you want to reply to
    ;; later, but don't want to forget about.
    ;; Adapted from doomemacs/modules@68a8e81 (MIT; see LICENSES/MIT.txt).
    (defadvice! fr/mu4e-capture-msg-to-agenda (arg)
      "Refile a message and add a entry in `+org-capture-emails-file' with a
deadline.  Default deadline is today.  With one prefix, deadline
is tomorrow.  With two prefixes, select the deadline."
      :override #'+mu4e/capture-msg-to-agenda
      (interactive "p")
      (let ((sec "^* Email")
            (msg (mu4e-message-at-point)))
        (when msg
          ;; put the message in the agenda
          (with-current-buffer (find-file-noselect
                                (expand-file-name +org-capture-emails-file org-directory))
            (save-excursion
              ;; find header section
              (goto-char (point-min))
              (when (re-search-forward sec nil t)
                (let (org-M-RET-may-split-line
                      (lev (org-outline-level))
                      (folded-p (invisible-p (line-end-position)))
                      (from (plist-get msg :from)))
                  (when (consp (car from)) ; Occurs when using mu4e 1.8+.
                    (setq from (car from)))
                  (unless (keywordp (car from)) ; If using mu4e <= 1.6.
                    (setq from (list :name (or (caar from) (cdar from)))))
                  ;; place the subheader
                  (when folded-p (show-branches))   ; unfold if necessary
                  (org-end-of-meta-data)            ; skip property drawer
                  (org-insert-todo-heading 1)       ; insert a todo heading
                  (when (= (org-outline-level) lev) ; demote if necessary
                    (org-do-demote))
                  ;; insert message, context tag, created time and deadline
                  (insert (concat "[#B] Respond to "
                                  "[[mu4e:msgid:"
                                  (plist-get msg :message-id) "]["
                                  (truncate-string-to-width
                                   (plist-get from :name) 25 nil nil t)
                                  " - "
                                  (truncate-string-to-width
                                   (plist-get msg :subject) 80 nil nil t)
                                  "]]. "))
                  (org-set-tags-to "@email")
                  (org-deadline nil
                                (cond ((= arg 1) (format-time-string "%Y-%m-%d"))
                                      ((= arg 4) "+1d")))
                  (org-set-property "CREATED" (format-time-string "[%Y-%m-%d %a %H:%M]"))
                  (org-update-parent-todo-statistics)

                  ;; blank-line
                  ;; (goto-char (org-entry-end-position))
                  ;; (newline)

                  ;; refold as necessary
                  ;; (if folded-p
                  ;;     (progn
                  ;;       (org-up-heading-safe)
                  ;;       (hide-subtree))
                  ;;   (hide-entry))
                  ))))
          ;; refile the message and update
          ;; (cond ((eq major-mode 'mu4e-view-mode)
          ;;        (mu4e-view-mark-for-refile))
          ;;       ((eq major-mode 'mu4e-headers-mode)
          ;;        (mu4e-headers-mark-for-refile)))
          (message "Refiled \"%s\" and added to the agenda for %s"
                   (truncate-string-to-width
                    (plist-get msg :subject) 40 nil nil t)
                   (cond ((= arg 1) "today")
                         ((= arg 4) "tomorrow")
                         (t         "later"))))))
  ))
