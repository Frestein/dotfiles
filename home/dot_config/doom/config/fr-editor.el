;;; config/fr-editor.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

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
