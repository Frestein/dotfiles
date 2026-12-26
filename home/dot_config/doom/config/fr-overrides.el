;;; config/fr-overrides.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-FileCopyrightText: 2014-2026 Henrik Lissner
;; SPDX-License-Identifier: GPL-3.0-or-later AND MIT
;; Generated from overrides.org - do not edit directly.

;; Adapted Doom Emacs functions.

(when (modulep! :completion vertico)
  (when (modulep! :config default +bindings)
    ;; Adapted from doomemacs/doomemacs@20393c7.
    (defadvice! fr/man-or-woman ()
      "Use `consult-man' at point when possible, falling back to `woman'."
      :override #'+default/man-or-woman
      (interactive)
      (if (and (not (featurep :system 'macos))
               (executable-find "man"))
          (if (fboundp #'consult-man)
              (consult-man (Man-default-man-entry))
            (call-interactively (or (command-remapping #'man) #'man)))
        (call-interactively #'woman)))))

(when (modulep! :lang org)
  (after! org
    ;; Adapted from doomemacs/modules@e32ae698.  Upstream `+org/dwim-at-point'
    ;; now handles toc-org headings and `org-archive-tag'; keep only the local
    ;; embedded Org-srs entry branch.
    (defadvice! fr/org-srs-embed-dwim-a (fn &optional arg)
      "Use `org-srs-embed-dwim' on embedded entries, else call FN with ARG."
      :around #'+org/dwim-at-point
      (if (and (modulep! :app srs)
               (fboundp 'fr/org-srs-embed-entry-at-point-p)
               (fr/org-srs-embed-entry-at-point-p))
          (call-interactively #'org-srs-embed-dwim)
        (funcall fn arg)))))

(when (modulep! :email mu4e)
  (after! mu4e
    ;; Adding emails to the agenda.
    ;; Perfect for when you see an email you want to reply to
    ;; later, but don't want to forget about.
    ;; Adapted from doomemacs/modules@68a8e81.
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
                         (t         "later"))))))))
