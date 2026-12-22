;;; config/fr-org-roam.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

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
