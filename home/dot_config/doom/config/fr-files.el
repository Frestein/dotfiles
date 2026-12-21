;;; fr-files.el -*- lexical-binding: t; -*-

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

(when (modulep! :emacs tramp)
  ;; GNU coreutils `readlink' quotes its output when stdout is a TTY.
  ;; TRAMP reads the output through a PTY, so `file-truename' returns
  ;; a shell-quoted name like "'/path with spaces'".  Dired then treats
  ;; the quotes as part of the directory name and fails.  Piping through
  ;; `cat' makes stdout a pipe, so `readlink' prints the raw name.
  (after! tramp-sh
    (setq tramp-readlink-file-truename
          "if %m -h \"$1\"; then echo t; else echo nil; fi\n%r \"$1\" | cat"))

  (when (modulep! :tools lsp +eglot)
    (after! eglot
      (defadvice! fr/eglot--skip-remote-a (fn &rest args)
        "Call FN with ARGS only in non-remote buffers."
        :around #'eglot-ensure
        (unless (file-remote-p default-directory)
          (apply fn args)))))

  ;; Format remote buffers with formatters installed on the remote host.
  ;; TRAMP makes these formatter runs synchronous.
  (when (modulep! :editor format)
    (after! apheleia
      (setopt apheleia-remote-algorithm 'remote))))

(setopt image-auto-resize 'fit-window)
(setopt image-use-external-converter t)

(add-to-list 'auto-mode-alist '("\\.hei[cf]\\'" . image-mode))

(defun fr/image-random ()
  "Open a random image file from the current directory."
  (interactive)
  (let* ((dir default-directory)
         (files (directory-files dir t
                                 "\\.\\(jpg\\|jpeg\\|png\\|gif\\|bmp\\|svg\\|heic\\|heif\\)$" t))
         (file (nth (random (length files)) files)))
    (if file (find-file file) (message "No images in %s" dir))))

(map! :map image-mode-map
      :n "n" #'image-next-file
      :n "p" #'image-previous-file
      :n "c" #'image-crop
      :n "r" #'image-rotate
      :n "R" #'fr/image-random)

(setopt speedbar-prefer-window t)
