;;; config/fr-dirvish.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :emacs dired +dirvish)
  (defun fr/dirvish--file-mime (file)
    "Return the MIME type of FILE, or nil."
    (when (executable-find "file")
      (with-temp-buffer
        (when (zerop (call-process "file" nil t nil
                                   "--dereference" "--mime-type" "-b" file))
          (let ((mime (string-trim (buffer-string))))
            (unless (string-empty-p mime)
              mime))))))

  (defun fr/dirvish-copy-file-content ()
    "Copy the content of the file at point or the marked file to the clipboard."
    (interactive)
    (let ((files (dired-get-marked-files)))
      (when (> (length files) 1)
        (user-error "Mark exactly one file"))
      (let ((file (car files)))
        (unless (file-regular-p file)
          (user-error "Not a regular file"))
        (if (executable-find "wl-copy")
            (let ((mime (fr/dirvish--file-mime file)))
              (if (zerop (if mime
                             (call-process "wl-copy" file nil nil "--type" mime)
                           (call-process "wl-copy" file nil nil)))
                  (message "Copied %s to clipboard%s"
                           (file-name-nondirectory file)
                           (if mime (format " as %s" mime) ""))
                (user-error "wl-copy failed")))
          (with-temp-buffer
            (insert-file-contents file)
            (kill-new (buffer-string))
            (message "Copied %s to kill ring" (file-name-nondirectory file)))))))

  (use-package! dirvish
    :hook (doom-after-init . dirvish-peek-mode)
    :config
    (defun fr/dirvish--dotfiles-dir ()
      "Return the dot_config source directory for the current worktree."
      (expand-file-name
       "dot_config"
       (or (and (fboundp 'fr/chezmoi-source-dir)
                (fr/chezmoi-source-dir))
           (bound-and-true-p fr/chezmoi-dir)
           "~/.local/share/chezmoi/home/")))

    (defun fr/dirvish--sync-dotfiles-quick-access ()
      "Point the Dotfiles quick-access entry at the current worktree."
      (when-let* ((entry (assoc "C" dirvish-quick-access-entries))
                  (dir (fr/dirvish--dotfiles-dir)))
        (unless (equal (nth 1 entry) dir)
          (setf (nth 1 entry) dir)
          (setopt dirvish-quick-access-entries dirvish-quick-access-entries))))

    (setopt dirvish-quick-access-entries
            `(("h" "~/"                                 "Home")
              ("d" ,(xdg-user-dir "DOWNLOAD")           "Downloads")
              ("D" ,(xdg-user-dir "DOCUMENTS")          "Documents")
              ("v" ,(xdg-user-dir "VIDEOS")             "Videos")
              ("m" ,(xdg-user-dir "MUSIC")              "Music")
              ("c" ,(getenv "XDG_CONFIG_HOME")          "Config")
              ("C" ,(fr/dirvish--dotfiles-dir)          "Dotfiles")
              ("p" ,(xdg-user-dir "PICTURES")           "Pictures")
              ("P" "~/Projects/"                        "Projects")
              ("M" "/mnt/"                              "Drives")))
    (advice-add 'dirvish-quick-access :before
                #'fr/dirvish--sync-dotfiles-quick-access)

    (setopt dirvish-attributes '(collapse git-msg file-modes file-time)
            dirvish-side-attributes '(collapse))

    (when (modulep! :emacs dired +icons)
      (setopt dirvish-subtree-always-show-state t)
      (cl-callf append dirvish-attributes '(nerd-icons))
      (cl-callf append dirvish-side-attributes '(nerd-icons)))

    (when (modulep! :ui vc-gutter)
      ;; The vc-gutter module uses `diff-hl-dired-mode' + `diff-hl-margin-mode'
      ;; for diffs in dirvish buffers. `vc-state' uses overlays, so they won't be
      ;; visible in the terminal.
      (when (or (daemonp) (display-graphic-p))
        (push 'vc-state dirvish-side-attributes)))

    (dirvish-define-preview eza (file)
      "Use `eza' to generate directory preview."
      :require ("eza")
      (when (file-directory-p file)
        `(shell . ("eza" "-al" "--group" "--group-directories-first" "--icons=always" ,file))))

    (push 'eza dirvish-preview-dispatchers)

    (with-eval-after-load 'dirvish-widgets
      (cl-defmethod dirvish-media-metadata ((meta (head epub)))
        "Return metadata for EPUB file (file-based only)."
        (let* ((file (cdr meta))
               (attrs (file-attributes file))
               (minfo `((Title . ,(file-name-base file))
                        (Mod-date . ,(format-time-string "%Y-%m-%d %H:%M"
                                                         (file-attribute-modification-time attrs))))))
          (format "%s%s"
                  (dirvish-media--group-heading '("EPUB"))
                  (dirvish-media--format-metadata minfo '(Title Mod-date)))))

      ;; Added epub support
      (cl-defmethod dirvish-preview-dispatch ((recipe (head img)) dv)
        "Insert RECIPE as an image at preview window of DV."
        (with-current-buffer (dirvish--special-buffer 'preview dv t)
          (let ((img (cdr recipe)) buffer-read-only)
            (erase-buffer) (remove-overlays) (insert " ")
            (add-text-properties 1 2 `(display ,img rear-nonsticky t keymap ,image-map))
            (pcase-let ((`(,iw . ,ih) (image-size img)))
              (let* ((p-window (dv-preview-window dv))
                     (w-pad (max (round (/ (- (window-width p-window) iw) 2)) 0))
                     (h-pad (max (round (/ (- (window-height p-window) ih) 2)) 0)))
                (goto-char 1)
                (insert (make-string (if dirvish-show-media-properties 2 h-pad) ?\n)
                        (make-string w-pad ?\s))
                (when dirvish-show-media-properties
                  (let* ((beg (progn (goto-char (point-max)) (point)))
                         (file (with-current-buffer (cdr (dv-index dv))
                                 (dirvish-prop :index)))
                         (ext (downcase (or (file-name-extension file) "")))
                         (type (cond ((member ext dirvish-image-exts) 'image)
                                     ((member ext dirvish-video-exts) 'video)
                                     ((member ext dirvish-font-exts) 'font)
                                     ((equal ext "pdf") 'pdf)
                                     ((equal ext "epub") 'epub)
                                     (t (user-error "Not a media file")))))
                    (insert "\n\n\n" (dirvish-media-metadata (cons type file))
                            (make-string (* h-pad 2) ?\n))
                    (align-regexp beg (point) "\\(\\\t\\)[^\\\t\\\n]+" 1 4 t)
                    (goto-char 1)))))
            (current-buffer)))))

    ;; Added support for gnome-epub-thumbnailer,
    ;; refused to use dirvish-epub-thumbnailer-program
    (dirvish-define-preview epub (file preview-window)
      "Preview epub files.
Require: `epub-thumbnailer' or `gnome-epub-thumbnailer' (executable)"
      (when (equal ext "epub")
        (let* ((width (dirvish-media--img-size preview-window))
               (height (dirvish-media--img-size preview-window 'height))
               (cache (dirvish--img-thumb-name file width ".jpg"))
               (prog (or (executable-find "epub-thumbnailer")
                         (executable-find "gnome-epub-thumbnailer")))
               (args (when prog
                       (if (string-match-p "gnome-epub-thumbnailer" prog)
                           (list "--size" (number-to-string width) file cache)
                         (list file cache (number-to-string width))))))
          (if (and prog args)
              (if (file-exists-p cache)
                  `(img . ,(create-image cache nil nil :max-width width :max-height height))
                `(cache . (,prog ,@args)))
            nil))))

    (setopt mouse-1-click-follows-link nil)

    (map! :map dirvish-mode-map
          :n "l" #'fr/dired-find-file-dwim
          "<mouse-1>" #'dirvish-subtree-toggle-or-open
          "<mouse-2>" #'dired-mouse-find-file-other-window
          "<mouse-3>" #'dired-mouse-find-file
          :n "gd" #'dirvish-quick-access)

    (map! :map dirvish-mode-map
          :n "p" nil
          (:prefix ("p" . "paste")
           :n "p" #'dirvish-yank
           :n "m" #'dirvish-move
           :n "c" #'fr/dired-save-clipboard-to-file))

    (map! :map dirvish-mode-map
          :n "yc" #'fr/dirvish-copy-file-content))

  (map! :leader
        (:prefix "f"
         :desc "Open directory in dirvish" "M" #'dirvish)))
