;;; tools/translate/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defun fr/translate--parse (task)
  "Parse TASK with the Google parser appropriate for its source buffer."
  (let* ((translator (oref task translator))
         (buffer (car (oref translator bounds)))
         (read-only (and (buffer-live-p buffer)
                         (buffer-local-value 'buffer-read-only buffer))))
    (gt-parse (if read-only
                  (gt-google-summary-parser)
                (gt-google-parser))
              task)))

(defun fr/translate--engine ()
  "Return a Google engine that adapts its parser to the source buffer."
  (gt-google-engine :tag "Google (auto)" :parse #'fr/translate--parse))

(defun fr/translate--render-list ()
  "Return the renderers appropriate for the current buffer."
  (list (gt-overlay-render :if 'read-only :type 'after :sface nil)
        (gt-buffer-render)))

(defun fr/translate--translator-info (info)
  "Replace adaptive helper names in translator INFO with readable labels."
  (list (nth 0 info)
        (if (equal (nth 1 info) "fr/translate--engine")
            "Google (auto)"
          (nth 1 info))
        (if (or (equal (nth 2 info) "fr/translate--render")
                (and (string-match-p "gt-overlay-render" (nth 2 info))
                     (string-match-p "gt-buffer-render" (nth 2 info))))
            "buffer/overlay (auto)"
          (nth 2 info))))

(defun fr/translate--completion-table-with-symbol-category (table)
  "Return completion TABLE with its category metadata normalized to a symbol."
  (lambda (input pred action)
    (if (eq action 'metadata)
        (let ((metadata (funcall table input pred action)))
          (cons 'metadata
                (mapcar (lambda (entry)
                          (if (and (eq (car entry) 'category)
                                   (stringp (cdr entry)))
                              (cons 'category (intern (cdr entry)))
                            entry))
                        (cdr metadata))))
      (funcall table input pred action))))

(defun fr/translate--merge-presets (presets key value)
  "Return PRESETS with KEY mapped to VALUE, replacing any existing entry."
  (append (cl-remove-if (lambda (entry) (equal (car entry) key)) presets)
          (list (cons key value))))

;; `gt-speak' is autoloaded from gt-core, so it can run without loading gt.
;; Configure TTS here to make the first call work.
(after! gt-core
  (require 'gt-engine-google)
  (setopt gt-tts-native-engine 'google-tts)
  (setopt gt-tts-speaker "mpv --no-terminal --keep-open=no")
  (cl-defmethod gt-speech ((_ (eql 'google-tts)) text lang &optional play-fn)
    (gt-speech (gt-google-engine) text lang play-fn)))

(use-package! gt
  :hook (gt-buffer-render-init . visual-line-mode)
  :commands (gt-setup gt-switch-translator gt-translate gt-speak)
  :custom
  (gt-langs '(en ru))
  :config
  ;; gt reports its completion category as a string, which breaks
  ;; `completion-category-get' on Emacs 31.
  (advice-add 'gt-make-completion-table :filter-return
              #'fr/translate--completion-table-with-symbol-category)
  (advice-add 'gt-translator-info :filter-return
              #'fr/translate--translator-info)

  ;; Make the adaptive components available in gt-setup's menus.
  (let ((takers (gt-ensure-plain gt-preset-takers))
        (engines (gt-ensure-plain gt-preset-engines))
        (renders (gt-ensure-plain gt-preset-renders)))
    (setq gt-preset-takers
          (lambda ()
            (fr/translate--merge-presets takers "word (no pick)"
                                         (gt-taker :text 'word :pick nil))))
    (setq gt-preset-engines
          (lambda ()
            (fr/translate--merge-presets engines "Google (auto)"
                                         #'fr/translate--engine)))
    (setq gt-preset-renders
          (lambda ()
            (fr/translate--merge-presets renders "buffer/overlay (auto)"
                                         (fr/translate--render-list)))))

  (setq gt-preset-translators
        `((google
           . ,(gt-translator
               :taker (gt-taker :text 'word)
               :engines #'fr/translate--engine
               :render (fr/translate--render-list)))
          (google-replace
           . ,(gt-translator
               :taker (gt-taker :text 'word :pick nil)
               :engines (gt-google-engine :parse (gt-google-summary-parser))
               :render (gt-insert-render :type 'replace)))))

  (setq gt-default-translator (clone (alist-get 'google gt-preset-translators)))

  (set-popup-rule! (regexp-quote "*gt-result*")
    :actions '(fr/+popup-display-dynamic-side) :height .5 :width .5 :slot 1 :ttl 0))

(add-hook! doom-after-modules-config :append #'fr/translate--init-map-h)
