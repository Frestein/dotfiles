;;; config/fr-dired.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :emacs dired)
  (setopt delete-by-moving-to-trash t)
  (setopt dired-mouse-drag-files t)
  (setopt mouse-drag-and-drop-region-cross-program t)

  (defun fr/dired-find-file-dwim (&optional arg)
    "Open file(s) at point DWIM-style.

If a rule from `dired-guess-shell-alist-user' matches the current
file(s), run its first command detached from Emacs. Pty is
disabled for the subprocess: a short-lived launcher like
`xdg-open' would otherwise tear down the pty on exit and the
spawned player (e.g. mpv) would receive SIGHUP and die.
Otherwise, fall back to `dired-find-file'.

With a universal prefix argument (ARG), ignore external handler
rules and always open via `dired-find-file' instead."
    (interactive "P")
    (let* ((files (dired-get-marked-files))
           (guess (and (not arg)
                       (cl-loop for (re . cmds) in dired-guess-shell-alist-user
                                when (and (stringp re)
                                          (cl-every (lambda (f)
                                                      (string-match-p
                                                       re (file-name-nondirectory f)))
                                                    files))
                                return (cond ((stringp cmds) cmds)
                                             ((stringp (car cmds)) (car cmds)))))))
      (if guess
          (let* ((process-connection-type nil)
                 (argv (append (split-string-shell-command guess) files)))
            (apply #'start-process (concat "fr-dired-" (car argv)) nil argv))
        (dired-find-file))))

  (defun fr/dired-rename-dwim (arg)
    "Rename the file at point or the marked files.

Without ARG, edit the names in the Dired buffer with `wdired', so
several files can be renamed at once.  With ARG, fall back to
`dired-do-rename', which prompts for one target name or directory
and also renames visiting buffers."
    (interactive "P")
    (if arg
        (dired-do-rename arg)
      (wdired-change-to-wdired-mode)))

  (defun fr/dired--clipboard-text ()
    "Return non-empty clipboard text, or nil."
    (let ((text (or (and (fboundp 'fr/clipboard-paste)
                         (fr/clipboard-paste))
                    (and (fboundp 'gui-get-selection)
                         (or (gui-get-selection 'CLIPBOARD 'UTF8_STRING)
                             (gui-get-selection 'CLIPBOARD 'STRING)))
                    (and (fboundp 'x-get-clipboard)
                         (x-get-clipboard))
                    (and (not (fr/clipboard-owned-p))
                         (fboundp 'fr/wl-clipboard-text)
                         (fr/wl-clipboard-text))
                    (and interprogram-paste-function
                         (funcall interprogram-paste-function)))))
      (and (stringp text)
           (not (string-empty-p text))
           text)))

  (defconst fr/dired--mime-extensions
    '(("application/json" . ".json")
      ("application/pdf" . ".pdf")
      ("application/xml" . ".xml")
      ("image/avif" . ".avif")
      ("image/bmp" . ".bmp")
      ("image/gif" . ".gif")
      ("image/heic" . ".heic")
      ("image/heif" . ".heif")
      ("image/jpeg" . ".jpg")
      ("image/png" . ".png")
      ("image/svg+xml" . ".svg")
      ("image/tiff" . ".tiff")
      ("image/webp" . ".webp")
      ("text/csv" . ".csv")
      ("text/html" . ".html")
      ("text/markdown" . ".md")
      ("text/plain" . ".txt"))
    "File extensions for common clipboard MIME types.")

  (defun fr/dired--mime-base (mime)
    "Return MIME without parameters."
    (car (split-string mime ";" t)))

  (defun fr/dired--clipboard-types ()
    "Return MIME types offered by the Wayland clipboard."
    (when (and (executable-find "wl-paste")
               (not (fr/clipboard-owned-p)))
      (with-temp-buffer
        (when (zerop (call-process "wl-paste" nil t nil "--list-types"))
          (delete-dups
           (seq-filter (lambda (type)
                         (string-match-p "/" type))
                       (split-string (buffer-string) "\n" t)))))))

  (defun fr/dired--select-clipboard-mime (types &optional prompt)
    "Return the preferred MIME type from TYPES.
When PROMPT is non-nil, ask the user to choose."
    (let* ((types (delete-dups
                   (seq-filter (lambda (type) (string-match-p "/" type)) types)))
           (base (lambda (type) (fr/dired--mime-base type)))
           (preferred
            (or (cl-find-if (lambda (type)
                              (member (funcall base type)
                                      '("image/avif" "image/gif" "image/heic"
                                        "image/heif" "image/webp")))
                            types)
                (cl-find-if (lambda (type)
                              (string-prefix-p "image/" (funcall base type)))
                            types)
                (cl-find-if (lambda (type)
                              (equal (funcall base type) "application/pdf"))
                            types)
                (cl-find-if (lambda (type)
                              (equal (funcall base type) "text/plain"))
                            types)
                (cl-find-if (lambda (type)
                              (equal (funcall base type) "text/html"))
                            types)
                (car types))))
      (if (and prompt types)
          (completing-read "Clipboard MIME type: " types nil t nil nil preferred)
        preferred)))

  (defun fr/dired--clipboard-data (mime)
    "Return clipboard data for MIME as a unibyte string, or nil."
    (when (and mime
               (executable-find "wl-paste")
               (not (fr/clipboard-owned-p)))
      (with-temp-buffer
        (set-buffer-multibyte nil)
        (let ((coding-system-for-read 'no-conversion))
          (when (zerop (call-process "wl-paste" nil t nil
                                     "--no-newline" "--type" mime))
            (let ((data (buffer-string)))
              (unless (string-empty-p data)
                data)))))))

  (defun fr/dired--mime-extension (mime)
    "Return a file extension for MIME, or nil."
    (cdr (assoc (fr/dired--mime-base mime) fr/dired--mime-extensions)))

  (defun fr/dired--write-clipboard-file (file data binary &optional mime)
    "Write clipboard DATA to FILE and reveal it in Dired.
When BINARY is non-nil, write DATA without encoding conversion.
MIME is used only for the status message."
    (setq file (expand-file-name file))
    (when (or (directory-name-p file)
              (file-directory-p file))
      (user-error "Target is a directory"))
    (when (and (file-exists-p file)
               (not (y-or-n-p (format "Overwrite %s? " file))))
      (user-error "Aborted"))
    (let ((dir (file-name-directory file)))
      (when (and dir (not (file-directory-p dir)))
        (make-directory dir t)))
    (if binary
        (with-temp-buffer
          (set-buffer-multibyte nil)
          (insert data)
          (let ((coding-system-for-write 'no-conversion))
            (write-region (point-min) (point-max) file nil 'silent)))
      (let ((coding-system-for-write 'utf-8-unix))
        (with-temp-file file
          (insert data))))
    (when (equal (file-name-directory file) (dired-current-directory))
      (revert-buffer)
      (dired-goto-file file))
    (message "Saved clipboard%s to %s"
             (if mime (format " (%s)" (fr/dired--mime-base mime)) "")
             file))

  (defun fr/dired-save-clipboard-to-file ()
    "Save clipboard data to a file.
With a prefix argument, prompt for the clipboard MIME type."
    (interactive)
    (let* ((types (fr/dired--clipboard-types))
           (mime (fr/dired--select-clipboard-mime types current-prefix-arg))
           (data (and mime (fr/dired--clipboard-data mime)))
           (text (unless data (fr/dired--clipboard-text)))
           (mime (and data mime))
           (extension (and mime (fr/dired--mime-extension mime)))
           (file (read-file-name
                  (if mime
                      (format "Save clipboard (%s) to file: "
                              (fr/dired--mime-base mime))
                    "Save clipboard to file: ")
                  (dired-current-directory)
                  (and extension (concat "clipboard" extension)))))
      (cond
       (data
        (fr/dired--write-clipboard-file file data t mime))
       (text
        (fr/dired--write-clipboard-file file text nil))
       (t
        (user-error "Clipboard has no data")))))

  (defun fr/dired--init-map-h ()
    "Initialize dired keybindings."
    (map! :map dired-mode-map
          :n "l" #'fr/dired-find-file-dwim
          :n "r" #'fr/dired-rename-dwim
          :n "R" #'dired-do-redisplay
          :n "+" #'dired-create-empty-file
          :n "a" #'dired-create-empty-file
          :n "," #'dired-clean-directory
          :n "." #'dired-omit-mode
          :n "g." #'dired-omit-mode
          :n "ga" #'dired-find-alternate-file
          :v "u" #'dired-unmark)

    (when (modulep! :emacs dired +dirvish)
      (map! :map dired-mode-map
            :n "p" nil
            (:prefix ("p" . "paste")
             :n "p" #'dirvish-yank
             :n "m" #'dirvish-move
             :n "c" #'fr/dired-save-clipboard-to-file)))

    (map! :map dired-mode-map
          :localleader
          (:prefix ("i" . "image")
                   "m" 'image-dired-tag-files
                   "r" 'image-dired-delete-tag
                   "j" 'image-dired-jump-thumbnail-buffer
                   "i" 'image-dired-dired-display-image
                   "x" 'image-dired-dired-display-external
                   "." 'image-dired-display-thumb
                   "," 'image-dired-display-thumbs
                   [return] 'image-dired-display-thumb
                   [S-return] 'image-dired-display-thumbs
                   "a" 'image-dired-display-thumbs-append
                   "c" 'image-dired-dired-comment-files
                   "f" 'image-dired-mark-tagged-files
                   "t" 'image-dired-dired-toggle-marked-thumbs
                   "e" 'image-dired-dired-edit-comment-and-tags)))

  ;; Load after evil-collection.
  (add-hook! 'dired-mode-hook :append #'fr/dired--init-map-h)

  (after! dired
    (set-popup-rule! "^\\*image-dired"
      :actions '(fr/+popup-display-dynamic-side)
      :slot 20 :height 0.5 :width 0.5 :select t :quit nil :ttl 0)
    (+popup-cleanup-rules-h))

  (after! image-dired
    (setopt image-dired-thumbnail-storage 'standard-large)
    (setopt image-dired-external-viewer "swayimg")
    (setopt image-dired-thumb-size 200)

    (map! :map image-dired-thumbnail-mode-map
          [return] #'image-dired-display-this
          [S-return] #'image-dired-thumbnail-display-external))

  (after! dired-x
    (setopt dired-guess-shell-alist-user
            `(("\\.\\(?:jpe?g\\|png\\|gif\\|xpm\\|heic\\|heif\\)\\'" "xdg-open")
              ("\\.xcf\\'" "xdg-open")
              ("\\.csv\\'" "xdg-open")
              ("\\.\\(?:mp4\\|mkv\\|avi\\|flv\\|rm\\|rmvb\\|ogv\\)\\(?:\\.part\\)?\\'" "xdg-open")
              ("\\.\\(?:mp3\\|flac\\)\\'" "xdg-open")))
    (setopt dired-omit-files
            (concat dired-omit-files
                    "\\|^lost\\+found\\'"
                    "\\|^\\."))))
