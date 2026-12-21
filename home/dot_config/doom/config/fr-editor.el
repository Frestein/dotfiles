;;; fr-editor.el -*- lexical-binding: t; -*-

(setopt default-input-method "russian-computer")
(setopt calendar-week-start-day 1)
(setopt display-line-numbers-type 'relative)
(setopt confirm-kill-emacs nil)
(setopt recentf-max-saved-items 500)

(when (modulep! :editor word-wrap)
  (+global-word-wrap-mode 1))

(when (modulep! :editor evil)
  (setopt evil-echo-state nil)

  (after! evil
    ;; Move to the last line on G not beyond it
    (defun fr/evil-goto-line-dwim (count &rest _)
      "If COUNT is nil and current line is empty, move to previous line."
      (when (and (null count)
                 (looking-at-p "^$")
                 (not (bobp)))
        (previous-line)))

    (advice-add #'evil-goto-line :after #'fr/evil-goto-line-dwim)))

;; Move to the last line on M-> not beyond it
(defun fr/end-of-buffer-dwim (&rest _)
  "If current line is empty, move to previous line."
  (when (looking-at-p "^$")
    (previous-line)))

(advice-add #'end-of-buffer :after #'fr/end-of-buffer-dwim)

(map! :leader
      (:prefix "t"
       :desc "Automatic line breaking" "a" #'auto-fill-mode))

(when (modulep! :editor evil +dial)
  (defvar fr/cycle-at-point-global
    '((:data ("yes" "no") :case-fold t)
      (:data ("Yes" "No") :case-fold t)
      (:data ("True" "False") :case-fold t)
      (:data ("Enable" "Disable") :case-fold t)
      (:data ("enable" "disable") :case-fold t))
    "Cycle groups available in every programming buffer.")

  (defvar fr/cycle-at-point-groups
    '((lua-mode    (:data ("==" "~=")))
      (lua-ts-mode (:data ("==" "~="))))
    "Per-mode cycle groups, prepended to `fr/cycle-at-point-global'.")

  (defun fr/cycle-at-point--setup-h ()
    "Compose `cycle-at-point-list' for the current buffer."
    (when (derived-mode-p 'prog-mode 'conf-mode)
      (require 'cycle-at-point)
      (setq cycle-at-point-list
            (append (alist-get major-mode fr/cycle-at-point-groups)
                    fr/cycle-at-point-global
                    (cycle-at-point-preset nil t)))))

  (add-hook 'after-change-major-mode-hook #'fr/cycle-at-point--setup-h)

  (defun fr/cycle-at-point--standalone-p (beg end)
    "Return non-nil if BEG..END is not punctuation inside a symbol."
    (let ((symbol-syntax-p (lambda (char)
                             (memq (char-syntax char) '(?_ ?w)))))
      (or (/= end (1+ beg))
          (not (funcall symbol-syntax-p (char-after beg)))
          (not (funcall symbol-syntax-p (or (char-before beg) ?\s)))
          (not (funcall symbol-syntax-p (or (char-after end) ?\s))))))

  (defun fr/cycle-at-point-forward (&optional arg)
    "Cycle word at point, or first cyclable word forward on current line.
With prefix ARG, cycle backwards if ARG is negative.
Return non-nil if a word was cycled."
    (interactive "p")
    (let* ((orig-pos (point))
           (line-end (line-end-position))
           (cycle-data (cycle-at-point--impl-cycle-get-data-for-mode))
           found new-pos)
      (cond
       ((null cycle-data)
        (condition-case nil
            (progn (cycle-at-point arg) t)
          (error nil)))
       (t
        (save-excursion
          (goto-char orig-pos)
          (while (and (not found) (< (point) line-end))
            (pcase-let ((`(,words . (,beg . ,end))
                         (cycle-at-point--cycle-words cycle-data)))
              (if (and words (fr/cycle-at-point--standalone-p beg end))
                  (setq found t new-pos beg)
                (forward-char 1)))))
        (when found
          (goto-char new-pos)
          (cycle-at-point arg)
          t)))))

  (defun fr/case--words (string)
    "Split STRING into lowercase words at case and separator boundaries."
    (let* ((case-fold-search nil)
           (string (replace-regexp-in-string
                    "\\([[:lower:][:digit:]]\\)\\([[:upper:]]\\)"
                    "\\1_\\2" string)))
      (mapcar #'downcase (split-string string "[_-]+" t))))

  (defun fr/case--rotate (choices word)
    "Rotate CHOICES so WORD is last, as `recomplete' expects."
    (if-let* ((pos (seq-position choices word)))
        (append (seq-drop choices (1+ pos)) (seq-take choices (1+ pos)))
      choices))

  (defun fr/case--bounds ()
    "Return bounds of the symbol at point, spanning -_ separated words."
    (when-let* ((range (bounds-of-thing-at-point 'symbol)))
      (let ((beg (car range))
            (end (cdr range))
            prev)
        ;; Extend backward over separators into the previous word.
        (while (and (memq (char-before beg) '(?- ?_))
                    (not (eq prev beg)))
          (setq prev beg)
          (let ((prev-range
                 (save-excursion
                   (goto-char (max (point-min) (- beg 2)))
                   (bounds-of-thing-at-point 'symbol))))
            (when (and prev-range (= (cdr prev-range) (1- beg)))
              (setq beg (car prev-range)))))
        ;; Extend forward over separators into the next word.
        (setq prev nil)
        (while (and (memq (char-after end) '(?- ?_))
                    (not (eq prev end)))
          (setq prev end)
          (let ((next-range
                 (save-excursion
                   (goto-char (min (point-max) (+ end 2)))
                   (bounds-of-thing-at-point 'symbol))))
            (when (and next-range (= (car next-range) (1+ end)))
              (setq end (cdr next-range)))))
        ;; Keep surrounding separators outside the cycle.
        (save-excursion
          (goto-char beg)
          (skip-chars-forward "-_" end)
          (setq beg (point))
          (goto-char end)
          (skip-chars-backward "-_" beg)
          (setq end (point)))
        (when (< beg end) (cons beg end)))))

  (defun fr/cycle-case (&optional arg)
    "Cycle the case style of the symbol at point.
With prefix ARG, cycle backwards if ARG is negative."
    (interactive "p")
    (let ((range (fr/case--bounds)))
      (unless range (user-error "No symbol under cursor"))
      (let ((beg (car range))
            (end (cdr range)))
        (let* ((word (buffer-substring-no-properties beg end))
               (choices (fr/case--rotate
                         (delete-dups
                          (let* ((words (fr/case--words word))
                                 (snake (string-join words "_")))
                            (list (concat (car words)
                                          (mapconcat #'capitalize (cdr words) ""))
                                  (mapconcat #'capitalize words "")
                                  (string-join words "-")
                                  snake
                                  (upcase snake))))
                         word))
               (next (if (< (or arg 1) 0)
                         (nth (max 0 (- (length choices) 2)) choices)
                       (car choices))))
          (unless (equal next word)
            (delete-region beg end)
            (insert next))
          (message "%s" (string-join choices " → "))))))

  (defun fr/increment-dispatch ()
    "Increment number at point, else cycle word or case forward."
    (interactive)
    (let ((tick (buffer-modified-tick)))
      (let ((inhibit-message t))
        (call-interactively #'evil-numbers/inc-at-pt))
      (when (= tick (buffer-modified-tick))
        (unless (fr/cycle-at-point-forward 1)
          (fr/cycle-case 1)))))

  (defun fr/decrement-dispatch ()
    "Decrement number at point, else cycle word or case backward."
    (interactive)
    (let ((tick (buffer-modified-tick)))
      (let ((inhibit-message t))
        (call-interactively #'evil-numbers/dec-at-pt))
      (when (= tick (buffer-modified-tick))
        (unless (fr/cycle-at-point-forward -1)
          (fr/cycle-case -1)))))

  (map! :n "C-a" #'fr/increment-dispatch
        :v "C-a" #'evil-numbers/inc-at-pt-incremental
        :v "C-S-a" #'evil-numbers/inc-at-pt
        :n "C-x" #'fr/decrement-dispatch
        :v "C-x" #'evil-numbers/dec-at-pt-incremental))

(global-set-key [remap delete-frame] #'delete-frame) ; Unbind doom/delete-frame-with-prompt

(map! :n "C-h" #'evil-window-left
      :n "C-j" #'evil-window-down
      :n "C-k" #'evil-window-up
      :n "C-l" #'evil-window-right
      :desc "Previous buffer" :n "<mouse-8>" #'previous-buffer
      :desc "Next buffer" :n "<mouse-9>" #'next-buffer
      :desc "Previous buffer" :n "H" #'previous-buffer
      :desc "Next buffer" :n "L" #'next-buffer
      :v "gss" #'sort-lines)

(map! :leader
      (:prefix "s"
       "p" nil))

(map! :leader
      "x" nil
      "e" #'embark-act
      :desc "Toggle scratch buffer" "S" #'doom/toggle-scratch-buffer
      (:prefix "s"
       (:prefix "p"
        :desc "Search project" "p" #'+default/search-project
        :desc "Search other project" "o" #'+default/search-other-project))
      (:prefix "i"
       :desc "Nerd" "n" #'nerd-icons-insert)
      (:prefix "h"
       :desc "Choose theme" "T" #'load-theme
       :desc "Toggle echo-area" "e" #'fr/toggle-echo-area-messages))

(after! which-key
  ;; HACK: In Doom's `map!', a labelled `:prefix' replaces the whole prefix
  ;; keymap, discarding earlier bindings. Since `config.org' loads after
  ;; modules, keep prefixes bare and add labels through which-key instead.
  (which-key-add-keymap-based-replacements doom-leader-map
    "A" (cons "app" (lookup-key doom-leader-map (kbd "A"))))
  (which-key-add-keymap-based-replacements
    (lookup-key doom-leader-map (kbd "s"))
    "p" (cons "project" (lookup-key doom-leader-map (kbd "s p")))
    "P" (cons "pass" (lookup-key doom-leader-map (kbd "s P")))))

(setopt bookmark-save-flag 1) ;; Save after every change
(setopt bookmark-default-file "~/.config/doom/bookmarks.eld")

(defun fr/org-edit-src-code-and-insert ()
  (when (fboundp 'evil-normal-state)
    (evil-normal-state))
  (org-edit-src-code)
  (run-with-timer 0.01 nil
                  (lambda ()
                    (when (fboundp 'evil-insert-state)
                      (evil-insert-state)))))

(when (modulep! :completion corfu)
  (after! corfu
    (setopt corfu-auto nil)
    (setopt corfu-auto-prefix 3)
    (setopt corfu-preselect 'first)))

(when (modulep! :completion corfu)
  (after! corfu
    (defun fr/corfu--comint-history-dwim (direction arg)
      "Handle DIRECTION/ARG in comint/eshell; return non-nil if handled."
      (when (and (or (eq major-mode 'eshell-mode)
                     (derived-mode-p 'comint-mode))
                 (not (and (frame-live-p corfu--frame)
                           (frame-visible-p corfu--frame))))
        (let ((n (or arg 1)))
          (if (derived-mode-p 'comint-mode)
              ;; Comint support
              (let ((cmd (if (eq direction 'next)
                             'comint-next-matching-input-from-input
                           'comint-previous-matching-input-from-input))
                    (opposite (if (eq direction 'next)
                                  'comint-previous-matching-input-from-input
                                'comint-next-matching-input-from-input)))
                (and (not (memq last-command (list cmd opposite)))
                     (> n 1)
                     (setq n (1+ n)))
                (call-interactively cmd)
                (setq this-command cmd))
            ;; Eshell support
            (let ((cmd (if (eq direction 'next)
                           'eshell-next-matching-input-from-input
                         'eshell-previous-matching-input-from-input))
                  (opposite (if (eq direction 'next)
                                'eshell-previous-matching-input-from-input
                              'eshell-next-matching-input-from-input)))
              (and (not (memq last-command (list cmd opposite)))
                   (> n 1)
                   (setq n (1+ n)))
              (call-interactively cmd)
              (setq this-command cmd))))))

    (defadvice! fr/corfu-dabbrev-or-next-a (fn &optional arg)
      :around #'+corfu/dabbrev-or-next
      (interactive "p")
      (or (fr/corfu--comint-history-dwim 'next arg)
          (funcall fn arg)))

    (defadvice! fr/corfu-dabbrev-or-last-a (fn &optional arg)
      :around #'+corfu/dabbrev-or-last
      (interactive "p")
      (or (fr/corfu--comint-history-dwim 'prev arg)
          (funcall fn arg)))))

(use-package! vertico-quick
  :after vertico
  :when (modulep! :completion vertico)
  :config
  (custom-set-faces!
    '(vertico-quick1 :inherit avy-lead-face)
    '(vertico-quick2 :inherit avy-lead-face-0))
  (map! :map vertico-map
        "M-j" #'vertico-quick-jump
        "M-i" #'vertico-quick-insert))

(setq abbrev-file-name (expand-file-name "abbrev.el" doom-user-dir))
(setq save-abbrevs nil)

(add-hook! '(text-mode-hook prog-mode-hook git-commit-mode-hook) #'abbrev-mode)

(defmacro define-abbrev! (table &rest definitions)
  "Expand abbrev DEFINITIONS for the given TABLE.
DEFINITIONS is a sequence of (i) string pairs mapping the
abbreviation to its expansion or (ii) a string and symbol pair
making an abbreviation to a function."
  (declare (indent 1))
  (unless (zerop (% (length definitions) 2))
    (error "Uneven number of key+command pairs"))
  `(if (abbrev-table-p ,table)
       (progn
         ,@(mapcar
            (lambda (pair)
              (let ((abbrev (nth 0 pair))
                    (expansion (nth 1 pair)))
                (if (stringp expansion)
                    `(define-abbrev ,table ,abbrev ,expansion)
                  `(define-abbrev ,table ,abbrev "" ,expansion))))
            (seq-split definitions 2)))
     (error "%s is not an abbrev table" ,table)))

(define-abbrev! global-abbrev-table
  "melinks" "https://linktr.ee/frestein"
  "medot"   "https://codeberg.org/Frestein/dotfiles"
  "megit"   "https://codeberg.org/Frestein"
  "mehub"   "https://github.com/Frestein"
  "meberg"  "https://codeberg.org/Frestein"
  ";links"  "https://linktr.ee/frestein"
  ";dot"    "https://codeberg.org/Frestein/dotfiles"
  ";git"    "https://codeberg.org/Frestein"
  ";hub"    "https://github.com/Frestein"
  ";berg"   "https://codeberg.org/Frestein")

(abbrev-table-put global-abbrev-table
                  :regexp "\\(?:^\\|[\t\s]+\\)\\(?1:[:;_].*\\|.*\\)")

(with-eval-after-load 'text-mode
  (define-abbrev! text-mode-abbrev-table
    ";smile"  "😃"
    ";laugh"  "🤣"
    ";clown"  "🤡"
    ";poo"    "💩"
    ";banana" "🍌"
    ";star"   "⭐")

  (abbrev-table-put text-mode-abbrev-table
                    :regexp "\\(?:^\\|[\t\s]+\\)\\(?1:[:;_].*\\|.*\\)"))

(with-eval-after-load 'org
  (abbrev-table-put org-mode-abbrev-table
                    :regexp "\\(?:^\\|[\t\s]+\\)\\(?1:[:;_].*\\|.*\\)"))

(defvar-local fr/auto-abbrev-table nil
  "Abbrev table for snippets that expand immediately after self-insert.")

(defvar fr/auto-abbrev-empty-table (make-abbrev-table)
  "Empty abbrev table used to isolate automatic expansion.")

(defun fr/auto-abbrev-expand-h ()
  "Expand an auto-abbrev after self-insertion."
  (when (and abbrev-mode fr/auto-abbrev-table)
    (let ((local-abbrev-table fr/auto-abbrev-table)
          (global-abbrev-table fr/auto-abbrev-empty-table))
      (expand-abbrev))))

(add-hook 'post-self-insert-hook #'fr/auto-abbrev-expand-h)

(defun fr/auto-abbrev-make-table (em-dash-enable-function)
  "Return an auto-expanding typography abbrev table using EM-DASH-ENABLE-FUNCTION.
EM-DASH-ENABLE-FUNCTION is used as the `:enable-function' property
of the em dash abbrev."
  (let ((table (make-abbrev-table)))
    (abbrev-table-put table :regexp "\\(?1:;.\\|<<\\|>>\\|--\\)")
    (abbrev-table-put table :case-fixed t)
    (dolist (vowel (string-to-list "аеиоуыэюя"))
      (define-abbrev table
        (string ?\; vowel)
        (string vowel ?\u0301)))
    (define-abbrev table "<<" "«")
    (define-abbrev table ">>" "»")
    (define-abbrev table "--" "—" nil
      :enable-function em-dash-enable-function)
    table))

(defun fr/text-auto-abbrev-em-dash-enabled-p ()
  "Return non-nil if an em dash may expand in the current text buffer."
  (not (and (derived-mode-p 'org-mode)
            (or (org-in-src-block-p)
                (org-in-verbatim-emphasis)))))

(defvar fr/text-auto-abbrev-table nil
  "Auto-expanding abbrev table for text and Org buffers.")

(setq fr/text-auto-abbrev-table
      (fr/auto-abbrev-make-table #'fr/text-auto-abbrev-em-dash-enabled-p))

(setq-hook! '(text-mode-hook org-mode-hook)
  fr/auto-abbrev-table fr/text-auto-abbrev-table)

(map! :i "C-c u" #'unexpand-abbrev)

(when (modulep! :editor format +lsp)
  (defcustom +format-with-lsp-disabled-modes
    '(css-mode
      css-ts-mode
      json-mode
      jsonc-mode
      json-ts-mode
      lua-mode
      lua-ts-mode)
    "Major modes in which LSP formatting should be automatically disabled."
    :type '(repeat symbol)
    :group 'apheleia)

  (defun +format-with-lsp--disable-on-enable ()
    "Turn off `+format-with-lsp-mode' when it's activated for certain modes."
    (when (and +format-with-lsp-mode
               (memq major-mode +format-with-lsp-disabled-modes))
      (+format-with-lsp-mode -1)))

  (add-hook! '+format-with-lsp-mode-hook #'+format-with-lsp--disable-on-enable))

(when (modulep! :editor format)
  ;; `apheleia-npx` markers fail to resolve executables on TRAMP hosts;
  ;; strip them for prettier so the direct executable is invoked.
  (after! apheleia
    (dolist (entry apheleia-formatters)
      (when (and (consp entry)
                 (consp (cdr entry))
                 (equal (nth 1 entry) "apheleia-npx")
                 (equal (nth 2 entry) "prettier"))
        (setcdr entry (cddr entry))))))

(when (modulep! :checkers syntax -flymake)
  (defun fr/flycheck-toggle-error-list ()
    "Toggle the error list for the current buffer."
    (interactive)
    (let ((win (get-buffer-window flycheck-error-list-buffer)))
      (if win
          (delete-window win)
        (flycheck-list-errors))))

  (after! flycheck
    (defadvice! fr/flycheck--skip-remote-a (fn &rest args)
      "Call FN with ARGS only in non-remote buffers."
      :around #'flycheck-buffer
      (unless (file-remote-p default-directory)
        (apply fn args))))

  (map! :leader
        (:prefix "x"
         :desc "Toggle flycheck" "x" #'fr/flycheck-toggle-error-list)))

(when (and (modulep! :checkers syntax -flymake)
           (executable-find "typos"))
  (flycheck-def-config-file-var flycheck-typos-toml typos
                                '(".typos.toml" "typos.toml"))

  (flycheck-define-checker typos
    "Spell check with typos."
    :command ("typos" "--format" "brief" source
              (config-file "--config" flycheck-typos-toml))
    :error-patterns
    ((error line-start
            (file-name) ":" line ":" column ": " (message)
            line-end))
    :modes (text-mode prog-mode yaml-mode toml-mode xml-mode
                      org-mode latex-mode typst-ts-mode markdown-mode gfm-mode
                      javascript-mode python-mode emacs-lisp-mode lisp-mode))

  (add-to-list 'flycheck-checkers 'typos))

(setopt eldoc-echo-area-use-multiline-p nil)

(when (modulep! :tools eval)
  (set-popup-rule! (regexp-quote "*eros inspect*")
    :actions '(fr/+popup-display-dynamic-side) :height .5 :width .5 :ttl 0 :slot 1 :modeline t))

;; BUG: ws-butler removes last line in Org files despite require-final-newline
;; https://github.com/lewang/ws-butler/issues/26
(when (modulep! :editor whitespace +trim)
  (after! ws-butler
    (add-to-list 'ws-butler-global-exempt-modes 'org-mode)))

(when (modulep! :ui smooth-scroll)
  ;; Disable ultra-scroll
  (remove-hook! '(doom-first-input-hook doom-first-file-hook) #'ultra-scroll-mode))

;; Disable good-scroll in so-long buffers.
(when (modulep! :ui smooth-scroll +interpolate)
  (after! so-long
    (add-to-list 'so-long-variable-overrides '(good-scroll-mode . nil))))

(when (modulep! :ui zen)
  (setopt +zen-text-scale 0.0)
  (setopt +zen-mixed-pitch-modes nil)
  (setopt writeroom-width 100))

(when (modulep! :ui hl-todo)
  (after! hl-todo
    (let ((fr/hl-todo-keyword-faces
           '(("TODO" (font-lock-variable-name-face bold) nil)
             ("FIX"  (error bold) nil)
             ("WARN"  (warning bold) ("WARNING" "XXX"))
             ("PERF"  (font-lock-variable-name-face bold) ("OPTIM" "PERFORMANCE" "OPTIMIZE"))
             ("NOTE"  (success bold) ("INFO"))
             ("TEST"  (font-lock-variable-name-face bold) ("TESTING" "PASSED" "FAILED")))))
      (dolist (e fr/hl-todo-keyword-faces)
        (let ((kw (car e)) (faces (cadr e)) (alts (caddr e)))
          (if (assoc kw hl-todo-keyword-faces)
              (when faces
                (setcdr (assoc kw hl-todo-keyword-faces) faces))
            (push (cons kw faces) hl-todo-keyword-faces))
          (dolist (a alts)
            (let ((existing (assoc a hl-todo-keyword-faces)))
              (if existing
                  (when faces (setcdr existing faces))
                (push (cons a faces) hl-todo-keyword-faces)))))))))

(use-package! colorful-mode
  :hook (doom-after-init . global-colorful-mode)
  :config
  (add-to-list 'global-colorful-modes 'conf-mode)
  (add-to-list 'colorful-extra-color-keyword-functions
               '(conf-mode . colorful-add-color-names))
  (when (modulep! :lang emacs-lisp)
    (add-to-list 'global-colorful-modes 'helpful-mode)
    (add-to-list 'colorful-extra-color-keyword-functions
                 '(helpful-mode . colorful-add-color-names)))
  :custom-face (colorful-base ((nil (:box nil)))))

(map! :leader
      (:prefix "t"
       :desc "Colorful mode" "C" #'global-colorful-mode))
