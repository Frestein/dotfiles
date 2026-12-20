;;; lang/typst/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defun +typst-common-config (mode)
  (when (modulep! +lsp)
    (set-eglot-client! mode '("tinymist"))
    (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append)))

(defun fr/typst-in-math-p ()
  "Return non-nil if point is inside a Typst math or formula node."
  (cl-block nil
    (when (derived-mode-p 'typst-ts-mode)
      (let ((node (treesit-node-at (point))))
        (while node
          (when (member (treesit-node-type node) '("math" "formula"))
            (cl-return t))
          (setq node (treesit-node-parent node)))
        nil))))

;; In Typst, `<label>` is markup/code syntax. In math, `<` and `>` are
;; operators, so they must not be paired there.
(defun fr/typst-electric-pair--insert-p (char)
  "Return non-nil if CHAR should be paired in Typst."
  (and (not (fr/typst-in-math-p))
       (or (not (memq char '(?* ?_)))
           (not (or (memq (char-syntax (or (char-before (1- (point))) ?\s))
                          '(?w ?_))
                    (memq (char-syntax (or (char-after) ?\s))
                          '(?w ?_)))))))

(defun fr/typst-electric-pair--matching-delimiter (char)
  "Return the matching Typst markup delimiter for CHAR, or nil."
  (pcase char
    (?< ?>)
    ((or ?* ?_ ?`) char)))

(defun fr/typst-electric-pair--delete-pair-p ()
  "Return non-nil if point is between a pair of custom Typst markup delimiters."
  (and (derived-mode-p 'typst-ts-mode)
       (not (use-region-p))
       (let ((close (fr/typst-electric-pair--matching-delimiter (char-before))))
         (and close (eq (char-after) close)))))

(defun fr/typst-electric-pair--wrap (char)
  "Wrap the active region with CHAR and its matching delimiter."
  (let* ((open (if (eq char ?>) ?< char))
         (close (if (eq char ?<) ?> char))
         (typed-pos (1- (point)))
         (mark-pos (mark))
         (beg (min typed-pos mark-pos))
         (end (max typed-pos mark-pos)))
    (delete-region typed-pos (1+ typed-pos))
    (save-excursion
      (goto-char end)
      (insert close)
      (goto-char beg)
      (insert open))
    (goto-char (if (= typed-pos beg) (1+ beg) (1+ end)))
    (deactivate-mark)))

(defun fr/typst-electric-pair--post-self-insert-h ()
  "Handle Typst markup pairs after self-inserting a character."
  (when (derived-mode-p 'typst-ts-mode)
    (let ((char last-command-event))
      (cond
       ((and (use-region-p) (memq char '(?* ?_ ?` ?< ?>)))
        (fr/typst-electric-pair--wrap char))
       ((memq char '(?* ?_ ?` ?<))
        (let ((close (fr/typst-electric-pair--matching-delimiter char)))
          (cond
           ((eq (char-after) close)
            (delete-char -1)
            (forward-char 1))
           ((fr/typst-electric-pair--insert-p char)
            (save-excursion (insert close))))))
       ((eq char ?>)
        (when (eq (char-after) ?>)
          (delete-char -1)
          (forward-char 1)))))))

(defun fr/typst-electric-pair-will-use-region ()
  "Return non-nil if the region should be preserved for Typst pair insertion."
  (and (derived-mode-p 'typst-ts-mode)
       (use-region-p)
       (memq last-command-event '(?* ?_ ?` ?< ?>))))

(defun fr/typst-electric-indent-guard (_char)
  "Return `no-indent' for CHAR during electric-pair's nested insertion."
  (unless electric-pair-mode 'no-indent))

(defun fr/typst-electric-pair-init-h ()
  "Set up electric-pair integration for Typst."
  (electric-pair-local-mode 1)
  (add-hook! 'electric-indent-functions :local #'fr/typst-electric-indent-guard)
  (add-hook! 'post-self-insert-hook :local #'fr/typst-electric-pair--post-self-insert-h))

(after! smartparens
  (add-to-list 'sp-ignore-modes-list 'typst-ts-mode))

(add-hook! typst-ts-mode #'fr/typst-electric-pair-init-h)
(add-hook! 'self-insert-uses-region-functions #'fr/typst-electric-pair-will-use-region)

(defun fr/typst-electric-pair-delete-pair-a (n &optional killflag)
  "Delete both custom Typst delimiters when point is between them."
  (when (and (eql n 1)
             (null killflag)
             (fr/typst-electric-pair--delete-pair-p))
    (delete-char 1)
    (delete-char -1)
    t))

(defun fr/typst-electric-pair--install-delete-advice ()
  "Install the Typst pair-deletion advice after other advices."
  (advice-remove 'delete-backward-char #'fr/typst-electric-pair-delete-pair-a)
  (advice-add 'delete-backward-char :before-until #'fr/typst-electric-pair-delete-pair-a))

(fr/typst-electric-pair--install-delete-advice)
(add-hook! 'doom-after-modules-config-hook :append #'fr/typst-electric-pair--install-delete-advice)

(use-package! typst-ts-mode
  :when (and (modulep! +tree-sitter) (treesit-available-p))
  :custom
  (typst-ts-enable-raw-blocks-highlight t)
  :config
  (setopt typst-ts-grammar-location (expand-file-name "tree-sitter/libtree-sitter-typst.so" user-emacs-directory))
  (setopt typst-ts-watch-options '("--open"))
  (setopt typst-ts-indent-offset 2)

  (after! dtrt-indent
    (add-to-list 'dtrt-indent-hook-mapping-list '(typst-ts-mode default typst-ts-indent-offset)))

  (after! editorconfig
    (add-to-list 'editorconfig-indentation-alist '(typst-ts-mode typst-ts-indent-offset)))

  (+typst-common-config 'typst-ts-mode)

  (map! :map typst-ts-mode-map
        :localleader
        "w" #'typst-ts-watch-mode
        (:prefix ("p" . "preview")
                 "P" #'typst-ts-compile-and-preview)))

(use-package! typst-preview
  :when (and (modulep! +preview)
             (executable-find "tinymist"))
  :init
  (setopt typst-preview-autostart t)
  (setopt typst-preview-open-browser-automatically t)
  :config
  (setopt typst-preview-browser "default")
  (setopt typst-preview-invert-colors "never")
  (setopt typst-preview-partial-rendering t)

  (map! :map typst-ts-mode-map
        :localleader
        (:prefix ("p" . "preview")
                 "p" #'typst-preview-mode
                 "s" #'typst-preview-send-position
                 "l" #'typst-preview-list-active-files
                 "c" #'typst-preview-clear-active-files)))
