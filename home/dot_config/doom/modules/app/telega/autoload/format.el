;;; app/telega/autoload/format.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defun fr/telega-format--apply (entity-type)
  "Apply ENTITY-TYPE to region or word at point."
  (let ((bounds (if (use-region-p)
                    (cons (region-beginning) (region-end))
                  (bounds-of-thing-at-point 'symbol))))
    (unless bounds
      (user-error "No active region and no word at point"))
    (telega-chatbuf-input-formatting-set (car bounds) (cdr bounds) entity-type)))

;;;###autoload
(defun fr/telega-format-bold ()
  "Apply bold formatting to region or word."
  (interactive)
  (fr/telega-format--apply '(:@type "textEntityTypeBold")))

;;;###autoload
(defun fr/telega-format-italic ()
  "Apply italic formatting to region or word."
  (interactive)
  (fr/telega-format--apply '(:@type "textEntityTypeItalic")))

;;;###autoload
(defun fr/telega-format-underline ()
  "Apply underline formatting to region or word."
  (interactive)
  (fr/telega-format--apply '(:@type "textEntityTypeUnderline")))

;;;###autoload
(defun fr/telega-format-strikethrough ()
  "Apply strikethrough formatting to region or word."
  (interactive)
  (fr/telega-format--apply '(:@type "textEntityTypeStrikethrough")))

;;;###autoload
(defun fr/telega-format-spoiler ()
  "Apply spoiler formatting to region or word."
  (interactive)
  (fr/telega-format--apply '(:@type "textEntityTypeSpoiler")))

;;;###autoload
(defun fr/telega-format-monospace ()
  "Apply monospace formatting to region or word."
  (interactive)
  (fr/telega-format--apply '(:@type "textEntityTypePre")))

;;;###autoload
(defun fr/telega-format-quote ()
  "Apply quote formatting to region or word."
  (interactive)
  (fr/telega-format--apply '(:@type "textEntityTypeBlockQuote")))

;;;###autoload
(defun fr/telega-format-link ()
  "Apply link formatting to region or word."
  (interactive)
  (fr/telega-format--apply
   (list :@type "textEntityTypeTextUrl" :url (read-string "URL: "))))

;;;###autoload
(defun fr/telega-format-clear ()
  "Clear formatting from region or word."
  (interactive)
  (fr/telega-format--apply nil))
