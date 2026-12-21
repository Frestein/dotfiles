;;; input/layout-bindings/test/layout-bindings-test.el --- Tests for layout-bindings -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; ERT tests for the layout-bindings module.

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'layout-bindings)

(defmacro layout-bindings-test-with-tables (&rest body)
  "Run BODY with fresh layout translation tables."
  (declare (indent 0))
  `(let ((layout-bindings-input-method "russian-computer")
         (saved-pairs layout-bindings--pairs)
         (saved-key-pairs layout-bindings--key-pairs)
         (saved-table layout-bindings--translated-to-english)
         (saved-key-table layout-bindings--key-translated-to-english))
     (unwind-protect
         (progn
           (layout-bindings--refresh-pairs)
           (layout-bindings--build-lookup-tables)
           ,@body)
       (setq layout-bindings--pairs saved-pairs
             layout-bindings--key-pairs saved-key-pairs
             layout-bindings--translated-to-english saved-table
             layout-bindings--key-translated-to-english saved-key-table))))

(ert-deftest layout-bindings-test-translate-string ()
  "Translate text in both directions."
  (layout-bindings-test-with-tables
    (should (equal (layout-bindings--translate-string "ghbdtn") "привет"))
    (should (equal (layout-bindings--translate-string "привет") "ghbdtn"))
    (should (equal (layout-bindings--translate-string "hello?") "руддщ,"))
    (should (equal (layout-bindings--translate-string "руддщ,") "hello?"))
    (should (equal (layout-bindings--translate-string "hello.") "руддщю"))
    (should (equal (layout-bindings--translate-string "руддщю") "hello."))
    (should (equal (layout-bindings--translate-string ",?.") ",?."))
    (should (equal (layout-bindings--translate-string "123 !?") "123 !?"))))

(ert-deftest layout-bindings-test-translate-region ()
  "Translate a region between layouts."
  (layout-bindings-test-with-tables
    (with-temp-buffer
      (insert "ghbdtn")
      (layout-bindings-translate-region (point-min) (point-max))
      (should (equal (buffer-string) "привет")))))

(ert-deftest layout-bindings-test-translate-region-properties ()
  "Preserve text properties and boundary markers in a region."
  (layout-bindings-test-with-tables
    (with-temp-buffer
      (insert (propertize "ghbdtn" 'face 'bold) "x")
      (let ((end-marker (copy-marker 7))
            (after-marker (copy-marker 8)))
        (layout-bindings-translate-region (point-min) 7)
        (should (equal (buffer-substring-no-properties (point-min) (point-max))
                       "приветx"))
        (should (eq (get-text-property (point-min) 'face) 'bold))
        (should (eq (get-text-property 3 'face) 'bold))
        (should (= (marker-position end-marker) 7))
        (should (= (marker-position after-marker) 8))))))

(ert-deftest layout-bindings-test-translate-word ()
  "Translate the word before point."
  (layout-bindings-test-with-tables
    (with-temp-buffer
      (insert "ghbdtn ")
      (goto-char (point-max))
      (layout-bindings-translate-word 1)
      (should (equal (buffer-string) "привет ")))))

(ert-deftest layout-bindings-test-char-fold-pairs ()
  "Produce valid char-fold entries."
  (layout-bindings-test-with-tables
    (let ((pairs (layout-bindings--char-fold-pairs)))
      (should (member '(?q "й") pairs))
      (should (member '(?? ",") pairs))
      (should (cl-every (lambda (entry)
                          (and (integerp (car entry))
                               (cl-every #'stringp (cdr entry))))
                        pairs)))))

(ert-deftest layout-bindings-test-quail-pairs ()
  "Derive layout pairs from the configured Quail input method."
  (layout-bindings-test-with-tables
    (should (member '(?q . ?й) layout-bindings--pairs))
    (should (member (cons (string-to-char "#") (string-to-char "№"))
                    layout-bindings--pairs))
    (should (member '(?& . ??) layout-bindings--pairs))
    (should (member '(?^ . ?:) layout-bindings--pairs))
    (should (member (cons ?$ (string-to-char ";"))
                    layout-bindings--pairs))
    (should (member (cons ?@ (string-to-char "\""))
                    layout-bindings--pairs))
    (should (member (cons (string-to-char "|") ?/) layout-bindings--pairs))
    (should (member '(?/ . ?.) layout-bindings--pairs))
    (should (member '(?? . ?,) layout-bindings--pairs))
    (should-not (cl-some (lambda (pair)
                           (= (car pair) (cdr pair)))
                         layout-bindings--pairs))
    (should (= (length layout-bindings--pairs)
               (length (seq-uniq (mapcar #'car layout-bindings--pairs)))))))

(ert-deftest layout-bindings-test-key-pairs ()
  "Exclude pairs that cannot be translated unambiguously as keys."
  (layout-bindings-test-with-tables
    (let ((ambiguous
           (list (cons ?& ??)
                 (cons ?^ ?:)
                 (cons ?$ (string-to-char ";"))
                 (cons ?@ (string-to-char "\""))
                 (cons ?/ ?.)
                 (cons ?? ?,)
                 (cons (string-to-char "|") ?/))))
      (dolist (pair ambiguous)
        (should (member pair layout-bindings--pairs))
        (should-not (member pair layout-bindings--key-pairs)))
      (should (member '(?q . ?й) layout-bindings--key-pairs))
      (should (= (length layout-bindings--pairs) 74))
      (should (= (length layout-bindings--key-pairs) 67))
      (should (eq (layout-bindings--translate-key-char ?н) ?y))
      (should (eq (layout-bindings--translate-key-char ?,) ?,))
      (should (eq (layout-bindings--translate-key-char ?/) ?/)))))

(ert-deftest layout-bindings-test-key-maps-skip-ambiguous-punctuation ()
  "Do not translate ambiguous punctuation in keymaps."
  (layout-bindings-test-with-tables
    (let ((ambiguous
           (list (cons ?& ??)
                 (cons ?^ ?:)
                 (cons ?$ (string-to-char ";"))
                 (cons ?@ (string-to-char "\""))
                 (cons ?/ ?.)
                 (cons ?? ?,)
                 (cons (string-to-char "|") ?/)))
          (fkp (layout-bindings--build-function-key-map))
          (ktm (layout-bindings--build-key-translation-map)))
      (dolist (pair ambiguous)
        (dolist (modifiers '(nil (control) (meta) (super)))
          (let ((event (event-convert-list
                        (append modifiers (list (cdr pair))))))
            (should-not (lookup-key fkp (vector event)))))
        (should-not (lookup-key ktm (vector (cdr pair)))))
      (should (equal (lookup-key fkp (vector (event-convert-list
                                              (list 'control ?н))))
                     (vector (event-convert-list (list 'control ?y)))))
      (should (eq (lookup-key ktm (vector ?н))
                  #'layout-bindings--translate-key-prompt)))))

(ert-deftest layout-bindings-test-function-key-map-modified-only ()
  "Keep unmodified keys out of `function-key-map'."
  (layout-bindings-test-with-tables
    (let ((map (layout-bindings--build-function-key-map)))
      (dolist (pair layout-bindings--key-pairs)
        (should-not (lookup-key map (vector (cdr pair)))))
      (should (equal (lookup-key map (vector (event-convert-list (list 'control ?н))))
                     (vector (event-convert-list (list 'control ?y)))))
      (should (equal (lookup-key map (vector (event-convert-list (list 'meta ?н))))
                     (vector (event-convert-list (list 'meta ?y))))))))

(ert-deftest layout-bindings-test-query-replace-map ()
  "Translate only unambiguous answer keys in `query-replace-map'."
  (layout-bindings-test-with-tables
    (let ((map (layout-bindings--query-replace-map)))
      (should (eq (lookup-key map (vector ?н)) 'act))
      (should (eq (lookup-key map (vector ?т)) 'skip))
      (should (eq (lookup-key map (vector ?ю)) 'act-and-exit))
      (should (eq (lookup-key map (vector ?,)) 'act-and-show))
      (should (eq (lookup-key map (vector ??)) 'help))
      (should (eq (lookup-key map (vector ?.)) 'act-and-exit))
      (should (eq (lookup-key map (vector ?\s)) 'act))
      (should (eq (lookup-key map (vector ?!)) 'automatic)))))

(ert-deftest layout-bindings-test-quail-input-method ()
  "Derive pairs for another keyboard-layout input method."
  (let ((saved-pairs layout-bindings--pairs)
        (saved-key-pairs layout-bindings--key-pairs)
        (layout-bindings-input-method "ukrainian-computer"))
    (unwind-protect
        (progn
          (layout-bindings--refresh-pairs)
          (should (> (length layout-bindings--pairs) 0)))
      (setq layout-bindings--pairs saved-pairs
            layout-bindings--key-pairs saved-key-pairs))))

(ert-deftest layout-bindings-test-quail-package-state ()
  "Keep the default Quail package when deriving layout pairs."
  (let ((saved-pairs layout-bindings--pairs)
        (saved-key-pairs layout-bindings--key-pairs)
        (saved-package (default-value 'quail-current-package))
        (layout-bindings-input-method "ukrainian-computer"))
    (unwind-protect
        (progn
          (layout-bindings--refresh-pairs)
          (should (> (length layout-bindings--pairs) 0))
          (should (eq (default-value 'quail-current-package)
                      saved-package)))
      (setq layout-bindings--pairs saved-pairs
            layout-bindings--key-pairs saved-key-pairs)
      (setq-default quail-current-package saved-package))))

(ert-deftest layout-bindings-test-quail-hooks ()
  "Do not run input method activation hooks while reading Quail maps."
  (let ((ran nil)
        (input-method-activate-hook (list (lambda () (setq ran t))))
        (quail-activate-hook (list (lambda () (setq ran t)))))
    (should (consp (layout-bindings--quail-entries "russian-computer")))
    (should-not ran)))

(ert-deftest layout-bindings-test-should-translate-key ()
  "Translate soft keys in command contexts."
  (let ((layout-bindings--force-translate nil)
        (bindings '((?й . nil)
                    (?ф . self-insert-command)
                    (?л . ignore)
                    (?с . undefined)
                    (?ц . evil-forward-word)
                    (?w . evil-forward-word))))
    (cl-letf (((symbol-function 'layout-bindings--command-context-p)
               (lambda () t))
              ((symbol-function 'key-binding)
               (lambda (key &rest _)
                 (cdr (assq (aref key 0) bindings)))))
      (dolist (key '(?й ?ф ?л ?с))
        (should (layout-bindings--should-translate-key-p key)))
      (dolist (key '(?ц ?w))
        (should-not (layout-bindings--should-translate-key-p key))))
    (cl-letf (((symbol-function 'layout-bindings--command-context-p)
               (lambda () nil)))
      (should-not (layout-bindings--should-translate-key-p ?й)))
    (let ((layout-bindings--force-translate t))
      (cl-letf (((symbol-function 'layout-bindings--command-context-p)
                 (lambda () nil)))
        (should (layout-bindings--should-translate-key-p ?ц))))))

(ert-deftest layout-bindings-test-should-translate-remapped-self-insert ()
  "Treat remapped `self-insert-command' bindings as soft."
  (let ((layout-bindings--force-translate nil))
    (cl-letf (((symbol-function 'layout-bindings--command-context-p)
               (lambda () t))
              ((symbol-function 'key-binding)
               (lambda (_key &optional _accept-default no-remap)
                 (if no-remap
                     'self-insert-command
                   'org-self-insert-command))))
      (should (layout-bindings--should-translate-key-p ?г))
      (should (layout-bindings--should-translate-key-p ?г (vector ?\C-c))))))

(ert-deftest layout-bindings-test-key-prompt ()
  "Translate a key sequence by force and command context."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (current-key-remap-sequence (vector ?н)))
      (let ((layout-bindings--force-translate t))
        (should (equal (layout-bindings--translate-key-prompt nil)
                       (vector ?y))))
      (let ((layout-bindings--force-translate nil))
        (with-temp-buffer
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector ?н))))
        (with-temp-buffer
          (special-mode)
          (let ((layout-bindings-inhibit-modes '(special-mode)))
            (should (equal (layout-bindings--translate-key-prompt nil)
                           (vector ?н)))))
        (with-temp-buffer
          (special-mode)
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector ?y))))))))

(ert-deftest layout-bindings-test-key-prompt-prefix ()
  "Translate the last key of a prefix sequence in command contexts."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (layout-bindings--force-translate nil)
          (current-key-remap-sequence (vector ?н))
          (prefix-map (make-sparse-keymap)))
      (cl-letf (((symbol-function 'layout-bindings--command-context-p)
                 (lambda () t))
                ((symbol-function 'key-binding)
                 (lambda (key &rest _)
                   (cond
                    ((equal key (vector ?\C-x)) prefix-map)
                    ((member key (list (vector ?н)
                                       (vector ?\C-x ?н)))
                     nil)
                    (t (error "Unexpected key: %S" key)))))
                ;; The translation map receives only the last event, while
                ;; `this-command-keys-vector' includes the whole sequence.
                ((symbol-function 'this-command-keys-vector)
                 (lambda (&rest _) (vector ?\C-x ?н))))
        (should (equal (layout-bindings--translate-key-prompt nil)
                       (vector ?y)))
        (let ((layout-bindings--force-translate t))
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector ?y)))))
      (cl-letf (((symbol-function 'layout-bindings--command-context-p)
                 (lambda () nil)))
        (should (equal (layout-bindings--translate-key-prompt nil)
                       (vector ?н)))))))

(ert-deftest layout-bindings-test-key-prompt-prefix-non-command-context ()
  "Translate the last key of a prefix sequence outside command contexts."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (layout-bindings--force-translate nil)
          (layout-bindings-inhibit-modes nil)
          (current-key-remap-sequence (vector ?г))
          (prefix-map (make-sparse-keymap)))
      (with-temp-buffer
        (cl-letf (((symbol-function 'this-command-keys-vector)
                   (lambda () (vector ?\C-c ?г)))
                  ((symbol-function 'key-binding)
                   (lambda (key &rest _)
                     (cond
                      ((equal key (vector ?\C-c)) prefix-map)
                      ((equal key (vector ?г)) 'self-insert-command)
                      (t nil)))))
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector ?u))))))))

(ert-deftest layout-bindings-test-key-prompt-single-non-command-context ()
  "Keep a single unmodified key unchanged outside command contexts."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (layout-bindings--force-translate nil)
          (layout-bindings-inhibit-modes nil)
          (current-key-remap-sequence (vector ?г)))
      (with-temp-buffer
        (cl-letf (((symbol-function 'this-command-keys-vector)
                   (lambda () (vector ?г)))
                  ((symbol-function 'key-binding)
                   (lambda (key &rest _)
                     (if (equal key (vector ?г))
                         'self-insert-command
                       nil))))
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector ?г))))))))

(ert-deftest layout-bindings-test-active-prefix ()
  "Detect a prefix when `this-command-keys-vector' includes the last key."
  (let ((prefix-map (make-sparse-keymap))
        (current-key-remap-sequence (vector ?г)))
    (cl-letf (((symbol-function 'key-binding)
               (lambda (key &rest _)
                 (and (equal key (vector ?\C-c)) prefix-map))))
      (cl-letf (((symbol-function 'this-command-keys-vector)
                 (lambda (&rest _) (vector ?\C-c ?г))))
        (should (equal (layout-bindings--active-prefix ?г)
                       (vector ?\C-c)))
        (should (equal (layout-bindings--active-prefix)
                       (vector ?\C-c))))
      (cl-letf (((symbol-function 'this-command-keys-vector)
                 (lambda (&rest _) (vector ?\C-c))))
        (should (equal (layout-bindings--active-prefix ?г)
                       (vector ?\C-c))))
      (cl-letf (((symbol-function 'this-command-keys-vector)
                 (lambda (&rest _) (vector ?г))))
        (should-not (layout-bindings--active-prefix ?г))))))

(ert-deftest layout-bindings-test-key-prompt-prefix-explicit-binding ()
  "Do not override an explicit binding under the active prefix."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (layout-bindings--force-translate nil)
          (layout-bindings-inhibit-modes nil)
          (current-key-remap-sequence (vector ?г))
          (prefix-map (make-sparse-keymap)))
      (with-temp-buffer
        (cl-letf (((symbol-function 'this-command-keys-vector)
                   (lambda () (vector ?\C-c ?г)))
                  ((symbol-function 'key-binding)
                   (lambda (key &rest _)
                     (cond
                      ((equal key (vector ?\C-c)) prefix-map)
                      ((equal key (vector ?г)) 'self-insert-command)
                      ((equal key (vector ?\C-c ?г)) 'some-command)
                      (t nil)))))
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector ?г))))))))

(ert-deftest layout-bindings-test-key-prompt-prefix-ambiguous-punctuation ()
  "Keep ambiguous punctuation unchanged after a prefix."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (layout-bindings--force-translate nil)
          (layout-bindings-inhibit-modes nil)
          (current-key-remap-sequence (vector ?,))
          (prefix-map (make-sparse-keymap)))
      (with-temp-buffer
        (cl-letf (((symbol-function 'this-command-keys-vector)
                   (lambda () (vector ?\C-c ?,)))
                  ((symbol-function 'key-binding)
                   (lambda (key &rest _)
                     (if (equal key (vector ?\C-c)) prefix-map nil))))
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector ?,))))
        (let ((current-key-remap-sequence
               (vector (event-convert-list (list 'control ?,)))))
          (should (equal (layout-bindings--translate-key-prompt nil)
                         (vector (event-convert-list (list 'control ?,))))))))))

(ert-deftest layout-bindings-test-read-char-advice ()
  "Translate direct character reads in a read context."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (layout-bindings--read-context :char)
          (unread-command-events (list ?н)))
      (should (eq (layout-bindings--read-char-a #'read-char) ?y)))))

(ert-deftest layout-bindings-test-read-char-regexp ()
  "Translate command reads selected by a regexp."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (layout-bindings--read-context nil)
          (this-command 'org-todo)
          (unread-command-events (list ?т)))
      (should (eq (layout-bindings--read-char-a #'read-char-exclusive) ?n)))))

(ert-deftest layout-bindings-test-force-translation ()
  "Force translation around short-answer prompts."
  (layout-bindings-test-with-tables
    (let ((layout-bindings-mode t)
          (unread-command-events (list ?н)))
      (should (eq (layout-bindings--force-translation-a
                   (lambda ()
                     (layout-bindings--read-char-a #'read-char)))
                  ?y)))))

(ert-deftest layout-bindings-test-map-y-or-n-p-actor ()
  "Keep forced translation out of map-y-or-n-p actor input."
  (let ((was-enabled (bound-and-true-p layout-bindings-mode)))
    (when was-enabled
      (layout-bindings-mode -1))
    (layout-bindings--uninstall-advice)
    (unwind-protect
        (layout-bindings-test-with-tables
          (let ((layout-bindings-mode t)
                (orig-map query-replace-map)
                (seen-map nil)
                (seen-force 'unset))
            (should-not (advice-member-p #'layout-bindings--force-translation-a
                                         'map-y-or-n-p))
            (should (eq (layout-bindings--map-y-or-n-p-a
                         (lambda (&rest _)
                           (setq seen-map query-replace-map
                                 seen-force (bound-and-true-p
                                             layout-bindings--force-translate))
                           'ok))
                        'ok))
            (should (eq (lookup-key seen-map (vector ?н)) 'act))
            (should-not (eq seen-map orig-map))
            (should (eq query-replace-map orig-map))
            (should-not seen-force)))
      (when was-enabled
        (layout-bindings-mode 1)))))

(ert-deftest layout-bindings-test-translate-event ()
  "Translate unambiguous character events."
  (layout-bindings-test-with-tables
    (should (eq (layout-bindings--translate-event ?н) ?y))
    (should (eq (layout-bindings--translate-event ?Й) ?Q))
    (should (eq (layout-bindings--translate-event (string-to-char "№"))
                (string-to-char "#")))
    (should (eq (layout-bindings--translate-event ??) ??))
    (should (eq (layout-bindings--translate-event ?/) ?/))
    (should (eq (layout-bindings--translate-event ?,) ?,))
    (should (eq (layout-bindings--translate-event
                 (event-convert-list (list 'control ?н)))
                (event-convert-list (list 'control ?y))))))

(ert-deftest layout-bindings-test-command-context ()
  "Detect command and text contexts."
  (cl-letf (((symbol-function 'layout-bindings--evil-command-state-p)
             (lambda () nil)))
    (with-temp-buffer
      (should-not (layout-bindings-default-command-context-p))
      (read-only-mode 1)
      (should (layout-bindings-default-command-context-p))))
  (with-temp-buffer
    (special-mode)
    (should (layout-bindings-default-command-context-p)))
  (with-temp-buffer
    (let ((layout-bindings-inhibit-modes '(special-mode)))
      (special-mode)
      (should-not (layout-bindings-default-command-context-p))))
  (with-temp-buffer
    (cl-letf (((symbol-function 'layout-bindings--evil-command-state-p)
               (lambda () t)))
      (should (layout-bindings-default-command-context-p))))
  (with-temp-buffer
    (let ((layout-bindings-inhibit-modes nil)
          (current-key-remap-sequence (vector ?г))
          (prefix-map (make-sparse-keymap)))
      (cl-letf (((symbol-function 'this-command-keys-vector)
                 (lambda () (vector ?\C-c ?г)))
                ((symbol-function 'key-binding)
                 (lambda (key &rest _)
                   (and (equal key (vector ?\C-c)) prefix-map))))
        (should (layout-bindings-default-command-context-p)))))
  (with-temp-buffer
    (special-mode)
    (let ((layout-bindings-inhibit-modes '(special-mode))
          (current-key-remap-sequence (vector ?г))
          (prefix-map (make-sparse-keymap)))
      (cl-letf (((symbol-function 'this-command-keys-vector)
                 (lambda () (vector ?\C-c ?г)))
                ((symbol-function 'key-binding)
                 (lambda (key &rest _)
                   (and (equal key (vector ?\C-c)) prefix-map))))
        (should-not (layout-bindings-default-command-context-p))))))

(ert-deftest layout-bindings-test-mode-lifecycle ()
  "Restore keymaps and advice across repeated mode toggles."
  (let ((was-enabled (bound-and-true-p layout-bindings-mode)))
    (when was-enabled
      (layout-bindings-mode -1))
    (let ((saved-ktm (default-value 'key-translation-map))
          (saved-fkp (keymap-parent function-key-map))
          (saved-char-fold layout-bindings-char-fold))
      (unwind-protect
          (progn
            (setq layout-bindings-char-fold nil)
            (layout-bindings-mode 1)
            (layout-bindings-mode 1)
            (should layout-bindings-mode)
            (should (advice-member-p #'layout-bindings--read-char-a 'read-char))
            (layout-bindings-mode -1)
            (should-not layout-bindings-mode)
            (should (equal (default-value 'key-translation-map) saved-ktm))
            (should (equal (keymap-parent function-key-map) saved-fkp))
            (should-not (advice-member-p #'layout-bindings--read-char-a
                                         'read-char))
            (layout-bindings-mode -1)
            (should (equal (default-value 'key-translation-map) saved-ktm))
            (should (equal (keymap-parent function-key-map) saved-fkp)))
        (when layout-bindings-mode
          (layout-bindings-mode -1))
        (setq layout-bindings-char-fold saved-char-fold)
        (when was-enabled
          (layout-bindings-mode 1))))))

(ert-deftest layout-bindings-test-restart ()
  "Reapply configuration without duplicating installed bindings."
  (let ((was-enabled (bound-and-true-p layout-bindings-mode))
        (saved-char-fold layout-bindings-char-fold))
    (unwind-protect
        (progn
          (setq layout-bindings-char-fold nil)
          (layout-bindings-restart)
          (should layout-bindings-mode)
          (should layout-bindings--active)
          (should (= (length layout-bindings--pairs) 74))
          (should (advice-member-p #'layout-bindings--read-char-a 'read-char)))
      (when (bound-and-true-p layout-bindings-mode)
        (layout-bindings-mode -1))
      (setq layout-bindings-char-fold saved-char-fold)
      (when was-enabled
        (layout-bindings-mode 1)))))

(provide 'layout-bindings-test)

;;; layout-bindings-test.el ends here
