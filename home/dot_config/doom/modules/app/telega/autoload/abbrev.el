;;; app/telega/autoload/abbrev.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/telega-in-code-block-p ()
  "Return t if point is inside a fenced code block (```)."
  (save-match-data
    (save-excursion
      (let* ((orig-pt (point))
             (bound (save-excursion
                      (if (get-char-property orig-pt 'field)
                          (progn
                            (goto-char (field-beginning orig-pt))
                            (line-beginning-position))
                        (point-min))))
             (inside nil))
        (goto-char bound)
        (while (re-search-forward "\\(?:^\\|\\s-\\)\\(```\\)" orig-pt t)
          (if (save-match-data
                (save-excursion
                  (end-of-line)
                  (skip-chars-backward " \t")
                  (> (point) (match-end 1))))
              (setq inside t)
            (setq inside (not inside))))
        inside))))

;;;###autoload
(defun fr/telega-in-inline-code-p ()
  "Return t if point is inside inline code: org verbatim (~/=) or markdown (`)."
  (save-excursion
    (save-match-data
      (or (org-in-verbatim-emphasis)
          (let ((pos (point)))
            (when (re-search-backward "`" (line-beginning-position) t)
              (let ((start (point)))
                (goto-char pos)
                (when (re-search-forward "`" (line-end-position) t)
                  (and (< start pos) (< pos (point)))))))
          (cl-oddp (count-matches "`" (line-beginning-position) (point)))
          (cl-oddp (count-matches "~" (line-beginning-position) (point)))
          (cl-oddp (count-matches "=" (line-beginning-position) (point)))))))

;;;###autoload
(defun fr/telega-auto-abbrev-em-dash-enabled-p ()
  "Return non-nil if an em dash may expand in the current Telega buffer."
  (not (or (fr/telega-in-code-block-p)
           (fr/telega-in-inline-code-p))))
