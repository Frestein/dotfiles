;;; config/fr-elfeed.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :app rss)
  (defun fr/elfeed-open-and-update ()
    "Wrapper to load the `elfeed' db from disk before opening, force update search and feeds."
    (interactive)
    (elfeed)
    (revert-buffer)
    (elfeed-update))

  (after! elfeed
    (setopt elfeed-search-filter "@2week +unread +awesome -reddit ")
    (setopt elfeed-search-remain-on-entry '(browse show yank))
    (setopt elfeed-search-title-max-width 100)

    (set-popup-rule! "^\\*elfeed-entry"
      :actions '(fr/+popup-display-dynamic-side) :height .75 :width .5 :ttl 0 :slot 1 :modeline t)
    (+popup-cleanup-rules-h)

    (map! :map elfeed-show-mode-map
          :n "q" #'elfeed-kill-buffer
          :n [escape] #'elfeed-kill-buffer
          :n [return] #'elfeed-show-visit)

    (map! :map elfeed-search-mode-map
          :n "R" #'elfeed-update
          :n [tab] #'elfeed-search-show-entry
          (:localleader
           :desc "Update feeds" "u" #'elfeed-update)))

  (map! :leader
        (:prefix "A"
         :desc "Elfeed" "n" #'elfeed)))

(when (modulep! :app rss +org)
  (after! elfeed-org
    ;; INFO: https://github.com/remyhonig/elfeed-org/issues/99
    (defadvice! fix/rmh-elfeed-org-import-trees (tree-id)
      "Get trees with `:ID:' property or tag of value TREE-ID.
Return trees with TREE-ID as the value of the id property or
with a tag of the same value. Setting an `:ID:' property is not
recommended but I support it for backward compatibility of
current users."
      :override #'rmh-elfeed-org-import-trees
      (org-element-map
          (org-element-parse-buffer)
          'headline
        (lambda (h)
          (when (or (member tree-id (org-get-tags h))
                    (equal tree-id (org-element-property :ID h)))
            h))))))
