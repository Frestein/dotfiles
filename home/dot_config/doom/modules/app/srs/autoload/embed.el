;;; app/srs/autoload/embed.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/org-srs-embed-entry-at-point-p ()
  "Return non-nil if point is in an exported Org-srs embedded entry."
  (and (derived-mode-p 'org-mode)
       (require 'org-srs-embed nil t)
       (not (memq (org-element-type (org-srs-embed-element-at-point))
                  '(comment keyword)))
       (save-excursion
         (and (org-srs-embed-goto-link-to-entry) t))))
