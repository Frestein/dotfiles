;;; app/srs/autoload/review.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun +org-srs-review-start-org-directory ()
  "Start a review session for items located in the `org-directory'."
  (interactive)
  (org-srs-review-start org-directory))
