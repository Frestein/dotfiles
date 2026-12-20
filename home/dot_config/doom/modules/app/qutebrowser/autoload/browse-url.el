;;; app/qutebrowser/autoloads/browse-url.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun +browse-url-qutebrowser-private (url &rest _)
  "Make `qutebrowser' open URL in private-browsing window."
  (interactive (browse-url-interactive-arg "Qutebrowser URL: "))
  (let ((process-environment (browse-url-process-environment)))
    (start-process "qutebrowser-private" nil
                   "qutebrowser" "--target" "private-window" url)))
