;;; input/layout-bindings/autoload/layout-bindings.el --- Command bindings for non-Latin keyboard layouts -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Author: Frestein
;; Version: 0.1.0
;; Package-Requires: ((emacs "30.1"))
;; Keywords: i18n, convenience

;;; Commentary:

;; Keep command bindings usable with a non-Latin keyboard layout.
;;
;; This file derives layout pairs from a Quail input method and installs
;; a baseline `function-key-map' translation for modified keys, a
;; context-aware `key-translation-map' for unmodified command keys and
;; prefix completions, read advice for single-key prompts and
;; `map-y-or-n-p', and layout-aware `char-fold' pairs.  It also provides
;; commands to translate text typed in the wrong layout.
;;
;; Runtime key translation skips translated characters that are also part
;; of `quail-keyboard-layout' (such as ASCII punctuation), because Emacs
;; cannot tell which layout produced them.  Text translation and
;; `char-fold' keep all pairs, including punctuation; a text string
;; without letters from either layout is left unchanged because its
;; direction is unknown.

;;; Code:

(require 'quail)
(require 'seq)
(require 'subr-x)

(defgroup layout-bindings nil
  "Use command bindings with a non-Latin keyboard layout."
  :group 'i18n
  :prefix "layout-bindings-")

(defcustom layout-bindings-input-method "russian-computer"
  "Quail input method used to derive layout pairs.
Use a keyboard-layout input method; after changing this value run
`layout-bindings-restart'."
  :type 'mule-input-method-string
  :group 'layout-bindings)

(defcustom layout-bindings-modifiers '(control meta super)
  "Modifiers to translate in `function-key-map'."
  :type '(repeat (choice (const control)
                         (const meta)
                         (const super)
                         (const hyper)
                         (const alt)
                         (const shift)))
  :group 'layout-bindings)

(defcustom layout-bindings-command-context-function
  #'layout-bindings-default-command-context-p
  "Function deciding whether unmodified keys act as commands."
  :type 'function
  :group 'layout-bindings)

(defcustom layout-bindings-inhibit-modes nil
  "Major modes where command translation is disabled."
  :type '(repeat symbol)
  :group 'layout-bindings)

(defcustom layout-bindings-agent-shell-integration t
  "Whether to use agent-shell prompt awareness."
  :type 'boolean
  :group 'layout-bindings)

(defcustom layout-bindings-terminal-modes
  '(term-mode vterm-mode ghostel-mode eat-mode eshell-mode shell-mode)
  "Major modes where unmodified keys should reach the terminal."
  :type '(repeat symbol)
  :group 'layout-bindings)

(defcustom layout-bindings-read-char-command-regexps
  '("^mu4e-.*"
    "^org-agenda"
    "^org-capture$"
    "^org-export-dispatch$"
    "^org-todo$"
    "^org-set-tags-command$"
    "^org-change-tag-in-region$")
  "Regexps for commands that read keys with layout translation."
  :type '(repeat regexp)
  :group 'layout-bindings)

(defcustom layout-bindings-char-fold t
  "Whether to add layout pairs to `char-fold-include'."
  :type 'boolean
  :group 'layout-bindings)

(defvar layout-bindings--pairs nil
  "Alist of all (ENGLISH . TRANSLATED) pairs derived from Quail.")

(defvar layout-bindings--key-pairs nil
  "Alist of (ENGLISH . TRANSLATED) pairs for runtime key translation.
Pairs whose translated character is also in `quail-keyboard-layout' are
excluded because that character cannot identify which layout produced it.")

(defvar layout-bindings--saved-function-key-parent nil
  "Parent of `function-key-map' before enabling the mode.")

(defvar layout-bindings--saved-key-translation-map nil
  "Default value of `key-translation-map' before enabling the mode.")

(defvar layout-bindings--translated-to-english nil
  "Alist of (TRANSLATED . ENGLISH) character pairs.")

(defvar layout-bindings--key-translated-to-english nil
  "Alist of (TRANSLATED . ENGLISH) pairs for runtime key translation.")

(defvar layout-bindings--force-translate nil
  "Non-nil to translate keys regardless of context.")

(defvar layout-bindings--read-context nil
  "Read translation context for the current command.
Values are nil (no additional context), `:char' (translate direct
single-key reads outside the minibuffer), or `:always' (translate all
single-key reads, including inside the minibuffer).")

(defvar layout-bindings--saved-char-fold-include nil
  "Value of `char-fold-include' before enabling the mode.")

(defvar layout-bindings--char-fold-installed nil
  "Non-nil when layout pairs are present in `char-fold-include'.")

(defvar layout-bindings--active nil
  "Non-nil while `layout-bindings-mode' has started installing bindings.
This guards repeated enables and failure rollback, unlike the public
`layout-bindings-mode' variable.")

(defvar layout-bindings--function-key-map-installed nil
  "Non-nil while the `function-key-map' parent is installed.")

(defvar layout-bindings--key-translation-map-installed nil
  "Non-nil while the `key-translation-map' default is installed.")

(defvar current-key-remap-sequence)

;; `quail-activate-hook' is run by Quail but not defined there.
(defvar quail-activate-hook)

;; `char-fold-include' is defined when `char-fold' loads.
(defvar char-fold-include)

(defun layout-bindings--to-char (object)
  "Convert OBJECT to a character when possible."
  (cond
   ((characterp object) object)
   ((and (stringp object) (= (length object) 1))
    (string-to-char object))
   (t nil)))

(defun layout-bindings--quail-entries (input-method)
  "Return Quail map entries for INPUT-METHOD.
Signal an error if INPUT-METHOD has no Quail map.  Keep the default
Quail package unchanged and do not run input method activation hooks."
  (with-temp-buffer
    (let ((quail-completion-buf
           (generate-new-buffer " *layout-bindings-quail-completion*"))
          (saved-package (default-value 'quail-current-package))
          (input-method-activate-hook nil)
          (quail-activate-hook nil))
      (unwind-protect
          (progn
            (activate-input-method input-method)
            (let ((map (and (fboundp 'quail-map) (quail-map))))
              (unless (and current-input-method map)
                (error "No Quail map for input method %s" input-method))
              (cdr map)))
        (setq-default quail-current-package saved-package)
        (when (buffer-live-p quail-completion-buf)
          (kill-buffer quail-completion-buf))))))

(defun layout-bindings--quail-entry-pairs (entry)
  "Return normalized pairs for Quail map ENTRY."
  (let ((key (car entry))
        (definition (cdr entry)))
    (when (and (characterp key)
               (consp definition)
               (not (functionp definition)))
      (let ((translated (ignore-errors
                          (quail-get-translation
                           (car definition)
                           (char-to-string key)
                           1))))
        (cond
         ((characterp translated)
          (list (cons key translated)))
         ((and (stringp translated) (= (length translated) 1))
          (list (cons key (string-to-char translated))))
         ((consp translated)
          (delq nil
                (mapcar (lambda (item)
                          (let ((char (layout-bindings--to-char item)))
                            (and char (cons key char))))
                        (cdr translated))))
         (t nil))))))

(defun layout-bindings--dedup-pairs (pairs)
  "Return PAIRS with duplicate English keys removed, keeping the first."
  (let ((seen (make-hash-table :test 'eql))
        (result nil))
    (dolist (pair pairs (nreverse result))
      (unless (gethash (car pair) seen)
        (puthash (car pair) t seen)
        (push pair result)))))

(defun layout-bindings--quail-pairs (input-method)
  "Return normalized (ENGLISH . TRANSLATED) pairs for INPUT-METHOD."
  (let ((pairs (seq-mapcat #'layout-bindings--quail-entry-pairs
                           (layout-bindings--quail-entries input-method))))
    (layout-bindings--dedup-pairs
     (seq-remove (lambda (pair)
                   (or (not (characterp (car pair)))
                       (not (characterp (cdr pair)))
                       (= (car pair) (cdr pair))))
                 pairs))))

(defun layout-bindings--key-pair-p (pair)
  "Return non-nil if PAIR can be translated unambiguously as a key.
A translated character that also exists in `quail-keyboard-layout' is
ambiguous, because the same character may come from the default layout."
  (not (memq (cdr pair)
             (string-to-list quail-keyboard-layout))))

(defun layout-bindings--refresh-pairs ()
  "Refresh layout pairs from `layout-bindings-input-method'."
  (setq layout-bindings--pairs
        (layout-bindings--quail-pairs layout-bindings-input-method))
  (setq layout-bindings--key-pairs
        (seq-filter #'layout-bindings--key-pair-p layout-bindings--pairs)))

(defun layout-bindings--build-lookup-tables ()
  "Build full and runtime reverse lookup tables from layout pairs."
  (setq layout-bindings--translated-to-english
        (mapcar (lambda (pair)
                  (cons (cdr pair) (car pair)))
                layout-bindings--pairs)
        layout-bindings--key-translated-to-english
        (mapcar (lambda (pair)
                  (cons (cdr pair) (car pair)))
                layout-bindings--key-pairs)))

(defun layout-bindings--char-fold-pairs ()
  "Return char-fold equivalence classes from all layout pairs."
  (mapcar (lambda (pair)
            (list (car pair) (char-to-string (cdr pair))))
          layout-bindings--pairs))

(defun layout-bindings--translate-key-char (char)
  "Translate CHAR from the configured input method to English for keys.
Ambiguous characters from the default layout are returned unchanged."
  (or (cdr (assq char layout-bindings--key-translated-to-english)) char))

(defun layout-bindings--soft-binding-p (binding)
  "Return non-nil if BINDING should yield to layout translation.
Bindings are soft when they are nil, `self-insert-command',
`undefined', or `ignore'."
  (or (null binding)
      (memq binding '(self-insert-command undefined ignore))))

(defun layout-bindings--evil-command-state-p ()
  "Return non-nil in Evil states that use command keys."
  (and (bound-and-true-p evil-state)
       (memq evil-state '(normal motion visual operator))))

(defun layout-bindings--agent-shell-command-context-p ()
  "Return non-nil when point is outside agent-shell live input."
  (not (and (fboundp 'agent-shell--point-in-live-input-p)
            (agent-shell--point-in-live-input-p))))

(defun layout-bindings--active-prefix (&optional key)
  "Return the active prefix key sequence before KEY, or nil.
KEY defaults to the single event in `current-key-remap-sequence'.
During `key-translation-map' translation, `this-command-keys-vector'
contains the events read for the current key sequence.  When its last
event is KEY, remove that event before checking whether the remaining
sequence resolves to a prefix keymap."
  (let* ((current (or key
                      (and (boundp 'current-key-remap-sequence)
                           (vectorp current-key-remap-sequence)
                           (= (length current-key-remap-sequence) 1)
                           (aref current-key-remap-sequence 0))))
         (keys (ignore-errors (this-command-keys-vector))))
    (when (and (vectorp keys) (> (length keys) 0))
      (when (and current
                 (equal (aref keys (1- (length keys))) current))
        (setq keys (seq-subseq keys 0 (1- (length keys)))))
      (and (> (length keys) 0)
           (keymapp (key-binding keys))
           keys))))

(defun layout-bindings-default-command-context-p ()
  "Return non-nil when unmodified keys should act as commands."
  (cond
   ((and layout-bindings-inhibit-modes
         (apply #'derived-mode-p layout-bindings-inhibit-modes))
    nil)
   ((layout-bindings--active-prefix) t)
   ((minibufferp) nil)
   ((bound-and-true-p isearch-mode) nil)
   ((bound-and-true-p transient--prefix) t)
   ((bound-and-true-p hydra-curr-map) t)
   ((layout-bindings--evil-command-state-p) t)
   ((and layout-bindings-agent-shell-integration
         (derived-mode-p 'agent-shell-mode))
    (layout-bindings--agent-shell-command-context-p))
   ((apply #'derived-mode-p layout-bindings-terminal-modes) nil)
   ((or buffer-read-only (derived-mode-p 'special-mode)) t)
   (t nil)))

(defun layout-bindings--command-context-p ()
  "Return non-nil when unmodified keys should act as commands."
  (and layout-bindings-command-context-function
       (funcall layout-bindings-command-context-function)))

(defun layout-bindings--should-translate-key-p (key &optional prefix)
  "Return non-nil if KEY should follow its translated counterpart.
PREFIX is the active prefix key sequence before KEY, if any.
Translation applies in a command context when KEY, and the full
sequence with PREFIX when non-nil, have soft bindings as defined by
`layout-bindings--soft-binding-p'.  Command remapping is ignored when
looking up bindings, so mode-specific remappings of
`self-insert-command' such as `org-self-insert-command' count as soft.
Forced translation ignores the context."
  (or layout-bindings--force-translate
      (and (layout-bindings--soft-binding-p (key-binding (vector key) nil t))
           (or (null prefix)
               (layout-bindings--soft-binding-p
                (key-binding (vconcat prefix (vector key)) nil t)))
           (layout-bindings--command-context-p))))

(defun layout-bindings--translate-key-prompt (_prompt)
  "Translate a key sequence from the configured input method.
The translation map is consulted for the last event of a sequence, so
prefix keys and keys read by `read-key-sequence' follow the same
context rules.  A soft key that completes a prefix sequence is
translated even outside a command context."
  (let ((key-sequence current-key-remap-sequence))
    (if (or (not (bound-and-true-p layout-bindings-mode))
            (not (vectorp key-sequence))
            (/= (length key-sequence) 1))
        key-sequence
      (let* ((key (aref key-sequence 0))
             (translated (layout-bindings--translate-key-char key))
             (prefix (layout-bindings--active-prefix key)))
        (if (or (eq translated key)
                (not (layout-bindings--should-translate-key-p key prefix)))
            key-sequence
          (vector translated))))))

(defun layout-bindings--translate-event (event)
  "Translate EVENT from the configured input method to English."
  (let* ((basic (event-basic-type event))
         (modifiers (event-modifiers event))
         (translated (and (characterp basic)
                          (layout-bindings--translate-key-char basic))))
    (if (or (not translated) (eq translated basic))
        event
      (if modifiers
          (event-convert-list (append modifiers (list translated)))
        translated))))

(defun layout-bindings--read-context-p ()
  "Return the active read translation context, or nil."
  (cond
   ((not (bound-and-true-p layout-bindings-mode)) nil)
   (layout-bindings--read-context layout-bindings--read-context)
   ((and (symbolp this-command)
         (not (minibufferp))
         (seq-some (lambda (regexp)
                     (string-match-p regexp (symbol-name this-command)))
                   layout-bindings-read-char-command-regexps))
    :char)
   (t nil)))

(defun layout-bindings--read-char-a (orig &rest args)
  "Translate characters read by ORIG with ARGS when appropriate."
  (let* ((context (layout-bindings--read-context-p))
         (event (apply orig args)))
    (if (and context
             (characterp (event-basic-type event))
             (or (eq context :always)
                 (not (minibufferp))))
        (layout-bindings--translate-event event)
      event)))

(defun layout-bindings--read-event-a (orig &rest args)
  "Translate events read by ORIG with ARGS when appropriate."
  (let* ((context (layout-bindings--read-context-p))
         (event (apply orig args)))
    (if (and context
             (characterp (event-basic-type event))
             (or (eq context :always)
                 (not (minibufferp))))
        (layout-bindings--translate-event event)
      event)))

(defun layout-bindings--force-translation-a (orig &rest args)
  "Call ORIG with ARGS and force layout translation."
  (if (not (bound-and-true-p layout-bindings-mode))
      (apply orig args)
    (let ((layout-bindings--force-translate t)
          (layout-bindings--read-context :always))
      (apply orig args))))

(defconst layout-bindings--force-functions
  '(y-or-n-p yes-or-no-p read-answer read-char-choice read-char-from-minibuffer)
  "Functions that read short answers with forced translation.")

(defun layout-bindings--query-replace-map ()
  "Return a copy of `query-replace-map' with translated answer keys.
Only answer keys bound in `query-replace-map' are translated, using the
runtime key pairs; the original map is left unchanged."
  (let ((map (copy-keymap query-replace-map)))
    (dolist (pair layout-bindings--key-pairs)
      (let ((binding (lookup-key query-replace-map (vector (car pair)))))
        (when (and binding (not (numberp binding)))
          (define-key map (vector (cdr pair)) binding))))
    map))

(defun layout-bindings--map-y-or-n-p-a (orig &rest args)
  "Call ORIG with ARGS using a layout-aware `query-replace-map'."
  (if (not (bound-and-true-p layout-bindings-mode))
      (apply orig args)
    (let ((query-replace-map (layout-bindings--query-replace-map)))
      (apply orig args))))

(defun layout-bindings--install-advice ()
  "Install layout translation advice.
Replace any obsolete forced-translation advice on `map-y-or-n-p' with
an advice that only translates answer keys."
  (advice-add 'read-char :around #'layout-bindings--read-char-a)
  (advice-add 'read-char-exclusive :around #'layout-bindings--read-char-a)
  (advice-add 'read-event :around #'layout-bindings--read-event-a)
  (dolist (fn layout-bindings--force-functions)
    (when (fboundp fn)
      (advice-add fn :around #'layout-bindings--force-translation-a)))
  (when (fboundp 'map-y-or-n-p)
    (advice-remove 'map-y-or-n-p #'layout-bindings--force-translation-a)
    (advice-add 'map-y-or-n-p :around #'layout-bindings--map-y-or-n-p-a)))

(defun layout-bindings--uninstall-advice ()
  "Remove layout translation advice.
Also remove obsolete forced-translation advice on `map-y-or-n-p'."
  (advice-remove 'read-char #'layout-bindings--read-char-a)
  (advice-remove 'read-char-exclusive #'layout-bindings--read-char-a)
  (advice-remove 'read-event #'layout-bindings--read-event-a)
  (dolist (fn layout-bindings--force-functions)
    (when (fboundp fn)
      (advice-remove fn #'layout-bindings--force-translation-a)))
  (when (fboundp 'map-y-or-n-p)
    (advice-remove 'map-y-or-n-p #'layout-bindings--map-y-or-n-p-a)
    (advice-remove 'map-y-or-n-p #'layout-bindings--force-translation-a)))

(defun layout-bindings--modifier-combinations (modifiers)
  "Return all combinations of MODIFIERS, including the empty one."
  (if (null modifiers)
      '(nil)
    (let ((rest (layout-bindings--modifier-combinations (cdr modifiers))))
      (append rest
              (mapcar (lambda (combination)
                        (cons (car modifiers) combination))
                      rest)))))

(defun layout-bindings--build-function-key-map ()
  "Build a `function-key-map' parent for the configured input method.
Only modified runtime key pairs are used; unmodified keys are
translated through `key-translation-map' instead."
  (let ((map (make-sparse-keymap)))
    (dolist (pair layout-bindings--key-pairs)
      (let ((english (car pair))
            (translated (cdr pair)))
        (dolist (modifiers (layout-bindings--modifier-combinations
                            layout-bindings-modifiers))
          (when modifiers
            (let ((from (event-convert-list
                         (append modifiers (list translated))))
                  (to (event-convert-list
                       (append modifiers (list english)))))
              (define-key map (vector from) (vector to)))))))
    map))

(defun layout-bindings--install-function-key-map ()
  "Install the layout translation map into `function-key-map'."
  (unless layout-bindings--function-key-map-installed
    (setq layout-bindings--saved-function-key-parent
          (keymap-parent function-key-map))
    (setq layout-bindings--function-key-map-installed t)
    (condition-case err
        (let ((map (layout-bindings--build-function-key-map)))
          (set-keymap-parent map layout-bindings--saved-function-key-parent)
          (set-keymap-parent function-key-map map))
      (error
       (layout-bindings--uninstall-function-key-map)
       (signal (car err) (cdr err))))))

(defun layout-bindings--uninstall-function-key-map ()
  "Restore `function-key-map' to its previous parent."
  (when layout-bindings--function-key-map-installed
    (set-keymap-parent function-key-map
                       layout-bindings--saved-function-key-parent)
    (setq layout-bindings--saved-function-key-parent nil
          layout-bindings--function-key-map-installed nil)))

(defun layout-bindings--build-key-translation-map ()
  "Build a `key-translation-map' for unmodified layout keys."
  (let ((map (make-sparse-keymap)))
    (dolist (pair layout-bindings--key-pairs)
      (define-key map (vector (cdr pair))
                  #'layout-bindings--translate-key-prompt))
    map))

(defun layout-bindings--install-key-translation-map ()
  "Install the layout translation map as the default."
  (unless layout-bindings--key-translation-map-installed
    (setq layout-bindings--saved-key-translation-map
          (default-value 'key-translation-map))
    (setq layout-bindings--key-translation-map-installed t)
    (condition-case err
        (let ((map (layout-bindings--build-key-translation-map)))
          (set-keymap-parent map layout-bindings--saved-key-translation-map)
          (set-default 'key-translation-map map))
      (error
       (layout-bindings--uninstall-key-translation-map)
       (signal (car err) (cdr err))))))

(defun layout-bindings--uninstall-key-translation-map ()
  "Restore the default `key-translation-map'."
  (when layout-bindings--key-translation-map-installed
    (set-default 'key-translation-map
                 layout-bindings--saved-key-translation-map)
    (setq layout-bindings--saved-key-translation-map nil
          layout-bindings--key-translation-map-installed nil)))

(defun layout-bindings--install-char-fold ()
  "Add layout pairs to `char-fold-include'."
  (when (and layout-bindings-char-fold
             (not layout-bindings--char-fold-installed)
             (require 'char-fold nil t))
    (setq layout-bindings--saved-char-fold-include char-fold-include)
    (setq layout-bindings--char-fold-installed t)
    (condition-case err
        (setopt char-fold-include
                (append char-fold-include (layout-bindings--char-fold-pairs)))
      (error
       (setq layout-bindings--char-fold-installed nil)
       (setopt char-fold-include layout-bindings--saved-char-fold-include)
       (setq layout-bindings--saved-char-fold-include nil)
       (signal (car err) (cdr err))))))

(defun layout-bindings--uninstall-char-fold ()
  "Restore `char-fold-include'."
  (when layout-bindings--char-fold-installed
    (setopt char-fold-include layout-bindings--saved-char-fold-include)
    (setq layout-bindings--saved-char-fold-include nil
          layout-bindings--char-fold-installed nil)))

(defun layout-bindings--letter-p (char)
  "Return non-nil if CHAR is a Unicode letter."
  (let ((category (get-char-code-property char 'general-category)))
    (and category
         (string-prefix-p "L" (symbol-name category)))))

(defun layout-bindings--translate-string (string)
  "Translate STRING between English and the configured input method.
Choose the direction from the letter characters of STRING.  Return
STRING unchanged when it has no letters from either layout, because
punctuation alone cannot show the direction.  Preserve text
properties."
  (let* ((chars (string-to-list string))
         (to-english
          (seq-some (lambda (char)
                      (and (layout-bindings--letter-p char)
                           (assq char layout-bindings--translated-to-english)))
                    chars))
         (to-russian
          (seq-some (lambda (char)
                      (and (layout-bindings--letter-p char)
                           (assq char layout-bindings--pairs)))
                    chars))
         (table (cond (to-english layout-bindings--translated-to-english)
                      (to-russian layout-bindings--pairs))))
    (if (null table)
        string
      (let ((pieces nil)
            (index 0))
        (dolist (char chars)
          (let ((translated (or (cdr (assq char table)) char)))
            (push (if (eq char translated)
                      (substring string index (1+ index))
                    (apply #'propertize
                           (char-to-string translated)
                           (text-properties-at index string)))
                  pieces))
          (setq index (1+ index)))
        (apply #'concat (nreverse pieces))))))

;;;###autoload
(defun layout-bindings-translate-region (start end)
  "Translate the region between START and END.
Preserve text properties and markers outside the changed text."
  (interactive "r")
  (let* ((original (buffer-substring start end))
         (translated (layout-bindings--translate-string original))
         (position (point)))
    (unless (equal original translated)
      (replace-region-contents start end (lambda () translated))
      (goto-char (min position (point-max))))))

;;;###autoload
(defun layout-bindings-translate-word (arg)
  "Translate ARG words before point."
  (interactive "p")
  (let* ((end (point))
         (start (save-excursion
                  (if (zerop arg)
                      (move-beginning-of-line 1)
                    (backward-word arg))
                  (point))))
    (layout-bindings-translate-region (min start end) (max start end))))

(defun layout-bindings--enable ()
  "Enable layout-aware command bindings."
  (unless layout-bindings--active
    (setq layout-bindings--active t)
    (condition-case err
        (progn
          (layout-bindings--refresh-pairs)
          (layout-bindings--build-lookup-tables)
          (layout-bindings--install-function-key-map)
          (layout-bindings--install-key-translation-map)
          (layout-bindings--install-char-fold)
          (layout-bindings--install-advice))
      (error
       (layout-bindings--disable)
       (signal (car err) (cdr err))))))

(defun layout-bindings--disable ()
  "Disable layout-aware command bindings.
Restore every installed resource even when one cleanup step fails."
  (when layout-bindings--active
    (setq layout-bindings--active nil)
    (unwind-protect
        (layout-bindings--uninstall-advice)
      (unwind-protect
          (layout-bindings--uninstall-char-fold)
        (unwind-protect
            (layout-bindings--uninstall-key-translation-map)
          (layout-bindings--uninstall-function-key-map))))))

;;;###autoload
(defun layout-bindings-restart ()
  "Restart layout bindings to apply configuration changes."
  (interactive)
  (layout-bindings-mode -1)
  (layout-bindings-mode 1))

;;;###autoload
(define-minor-mode layout-bindings-mode
  "Toggle layout-aware command bindings globally."
  :global t
  :group 'layout-bindings
  (if layout-bindings-mode
      (condition-case err
          (layout-bindings--enable)
        (error
         (setq-default layout-bindings-mode nil)
         (when (boundp 'global-minor-modes)
           (setq global-minor-modes
                 (delq 'layout-bindings-mode global-minor-modes)))
         (signal (car err) (cdr err))))
    (layout-bindings--disable)))

(provide 'layout-bindings)

;;; layout-bindings.el ends here
