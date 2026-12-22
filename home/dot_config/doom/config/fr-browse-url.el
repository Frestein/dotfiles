;;; config/fr-browse-url.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(setopt browse-url-text-browser (executable-find "cha"))

(defcustom eww-urls '("www.opennet.ru" "lwn.net" "www.phoronix.com")
  "List of domains to open using EWW browser."
  :type '(repeat string)
  :group 'eww)

(defun fr/browse-url-function (url &rest args)
  "Open URL with EWW if the host matches a domain in `eww-urls',
otherwise open it with the default browser."
  (let ((host (url-host (url-generic-parse-url url))))
    (if (member host eww-urls)
        (eww-browse-url url)
      (apply #'browse-url-default-browser url args))))

(setopt browse-url-browser-function #'fr/browse-url-function)

(map! :leader
      (:prefix "o"
       :desc "Open URL using generic browser" "g" #'browse-url-generic
       :desc "Open URL" "w" #'browse-url))
