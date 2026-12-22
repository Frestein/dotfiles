;;; config/fr-eww.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(after! eww
  (setopt eww-readable-urls '("lwn\\.net"))

  (setq-hook! 'eww-mode-hook doom-real-buffer-p t)

  (set-popup-rule! "^\\*.*eww\\*$"
    :actions '(fr/+popup-display-dynamic-side)
    :height .75 :width .5 :quit t :ttl nil :slot 1 :modeline t)
  (+popup-cleanup-rules-h)

  (defun fr/eww-browse-url-reuse-buffer (original-fn url &rest args)
    "If URL is already open in an EWW buffer, switch to it.
Otherwise call ORIGINAL-FN with URL and ARGS."
    (if-let ((buf (cl-find url (buffer-list)
                           :test 'string=
                           :key (lambda (b)
                                  (when (eq (buffer-local-value 'major-mode b) 'eww-mode)
                                    (with-current-buffer b
                                      (eww-current-url)))))))
        (pop-to-buffer buf)
      (apply original-fn url args)))

  (advice-add 'eww-browse-url :around #'fr/eww-browse-url-reuse-buffer)

  ;; IMHO, this is bad advice in my workflow
  (advice-remove 'eww #'+eww-open-in-fullscreen-if-interactive-a)

  (map! :map eww-mode-map
        [remap quit-window] nil ;; Delete remap to +eww/quit
        :n "Q" #'+eww/quit))

(setopt shr-color-visible-luminance-min 50)

(when (executable-find "rdrview")
  (after! eww
    (defcustom eww-rdrview-urls (regexp-opt '("www.opennet.ru" "www.phoronix.com"))
      "List of URLs to automatically enable `eww-rdrview-mode'."
      :type 'regexp
      :group 'eww)

    (define-minor-mode eww-rdrview-mode
      "Toggle whether to use `rdrview' to make EWW buffers more readable."
      :lighter " rdrview"
      (if eww-rdrview-mode
          (progn
            (setq eww-retrieve-command (list (executable-find "rdrview") "-T" "title,sitename,body" "-H"))
            (add-hook 'eww-after-render-hook #'eww-rdrview-update-title))
        (progn
          (setq eww-retrieve-command nil)
          (remove-hook 'eww-after-render-hook #'eww-rdrview-update-title))))

    (defun eww-rdrview-update-title ()
      "Change title key in `eww-data' with first line of buffer.
It should be the title of the web page as returned by `rdrview'."
      (save-excursion
        (goto-char (point-min))
        (plist-put eww-data :title (string-trim (thing-at-point 'line t))))
      (eww--after-page-change))

    (defun eww-rdrview-toggle-and-reload ()
      "Toggle `eww-rdrview-mode' and reload page in current EWW buffer."
      (interactive)
      (if eww-rdrview-mode (eww-rdrview-mode -1)
        (eww-rdrview-mode 1))
      (eww-reload))

    (defun eww-auto-rdrview ()
      "Enable `eww-rdrview-mode' only once for matching URLs."
      (let ((url (or (eww-current-url) "")))
        (when (and (string-match-p eww-rdrview-urls url)
                   (not eww-rdrview-mode))
          (eww-rdrview-toggle-and-reload))))

    (add-hook 'eww-after-render-hook #'eww-auto-rdrview)

    (defun fr/eww-readable (rdrview)
      "Toggle display of only the main \"readable\" parts of the current web page."
      (interactive "P" eww-mode)
      (if rdrview
          (eww-rdrview-toggle-and-reload)
        (eww-readable)))

    (map! :map eww-mode-map
          :n "R" #'fr/eww-readable)))
