;;; fr-system.el -*- lexical-binding: t; -*-

(use-package! xdg
  :demand t)

(setopt shell-file-name (executable-find "bash"))

(when (executable-find "fish")
  (setopt explicit-shell-file-name (executable-find "fish")))

(when (modulep! :term eshell)
  (after! eshell
    (setopt eshell-history-size 10000)
    (setopt eshell-buffer-maximum-lines 10000)
    (add-hook! 'eshell-output-filter-functions :append #'eshell-truncate-buffer)
    (setopt eshell-banner-message "")     ; Disable top banner message
    (setopt eshell-highlight-prompt nil)
    (setopt eshell-prompt-function #'fr/eshell-prompt-function)
    ;; Keep the mode line visible; Doom hides it in terminal buffers.
    (remove-hook! 'eshell-mode-hook #'mode-line-invisible-mode))

  (defun fr/eshell--init-map-h ()
    "Initialize eshell keybindings."
    (map! :map eshell-mode-map
          :n [return] #'eshell-send-input
          :n [S-return] #'+eshell/goto-end-of-prompt
          :i "C-p" #'eshell-previous-matching-input-from-input
          :i "C-n" #'eshell-next-matching-input-from-input
          :i "C-k" #'eshell-previous-prompt
          :i "C-j" #'eshell-next-prompt))

  (defun fr/eshell--init-env-h ()
    "Initialize the Eshell process environment."
    (setenv "TERM" "dumb-emacs-ansi"))

  (defcustom fr/eshell-omp-theme-file
    (expand-file-name "oh-my-posh/themes/eshell.omp.toml" (xdg-config-home))
    "Oh My Posh theme used for the Eshell prompt."
    :type 'file
    :group 'eshell)

  (defconst fr/eshell--omp-vi-colors
    '(("N" . "#458588")
      ("I" . "#B16286")
      ("V" . "#689D6A")
      ("R" . "#D79921"))
    "Foreground colors for Oh My Posh Vi mode letters.")

  (defun fr/eshell--omp-vi-mode ()
    "Return the Oh My Posh Vi mode letter for the current Evil state."
    (if (and (bound-and-true-p evil-local-mode)
             (bound-and-true-p evil-state))
        (pcase evil-state
          ('normal "N")
          ('visual "V")
          ('replace "R")
          ('replace-one "R")
          (_ "I"))
      "I"))

  (defun fr/eshell--omp-vi-color (mode)
    "Return the foreground color for Oh My Posh Vi MODE."
    (or (cdr (assoc mode fr/eshell--omp-vi-colors)) "#B16286"))

  (defun fr/eshell--omp-ansi (string)
    "Translate ANSI sequences in STRING to a string with `face' properties."
    (require 'ansi-color)
    (let* ((ansi-color-context nil)
           (result (ansi-color-apply string))
           (pos 0)
           (len (length result)))
      (while (< pos len)
        (let* ((next (or (next-single-property-change
                          pos 'font-lock-face result)
                         len))
               (face (get-text-property pos 'font-lock-face result)))
          (when face
            (put-text-property pos next 'face
                               (if (and (listp face) (consp (car face)))
                                   (apply #'append face)
                                 face)
                               result)
            (remove-list-of-text-properties pos next '(font-lock-face) result))
          (setq pos next)))
      result))

  (defun fr/eshell--omp-fallback ()
    "Return a plain Eshell prompt when Oh My Posh is unavailable."
    (concat (abbreviate-file-name default-directory) " "))

  (defun fr/eshell--omp-render (status)
    "Render the Oh My Posh prompt for STATUS, or return nil on failure."
    (when (and (not (file-remote-p default-directory))
               (executable-find "oh-my-posh")
               (file-readable-p fr/eshell-omp-theme-file))
      (let* ((window (get-buffer-window (current-buffer) t))
             (width (window-width window))
             (mode (fr/eshell--omp-vi-mode))
             (process-environment
              (cons (concat "POSH_VI_MODE=" mode)
                    (cl-remove-if (lambda (entry)
                                    (string-prefix-p "POSH_VI_MODE=" entry))
                                  process-environment)))
             (args (list "print" "primary"
                         "--config" fr/eshell-omp-theme-file
                         "--shell" "eshell"
                         "--pwd" (directory-file-name default-directory)
                         "--status" (number-to-string status)
                         "--terminal-width" (number-to-string width))))
        (with-temp-buffer
          (let ((coding-system-for-read 'utf-8-unix))
            (when (eql 0 (ignore-errors
                           (apply #'call-process "oh-my-posh" nil t nil args)))
              (let* ((output (fr/eshell--omp-ansi (buffer-string)))
                     (last-line (or (string-match "\n[^\n]*\\'" output) -1)))
                (unless (string-empty-p output)
                  (when (and (>= last-line 0)
                             (< (+ last-line 2) (length output))
                             (eq (aref output (1+ last-line)) ?\uE0B6))
                    (let ((mode-pos (+ last-line 2)))
                      (put-text-property mode-pos (1+ mode-pos)
                                         'fr/eshell-mode-marker t output)))
                  (if (string-suffix-p "\n" output)
                      (substring output 0 -1)
                    output)))))))))

  (defun fr/eshell-prompt-function ()
    "Return the two-line Eshell prompt rendered by Oh My Posh."
    (let* ((status (or eshell-last-command-status 0))
           (suffix (propertize "λ "
                               'face (if (zerop status)
                                         '(:inherit success :weight bold)
                                       '(:inherit error :weight bold))))
           (prompt (concat (or (fr/eshell--omp-render status)
                               (fr/eshell--omp-fallback))
                           suffix)))
      (add-text-properties 0 (length prompt)
                           '(read-only t rear-nonsticky (read-only))
                           prompt)
      prompt))

  (defun fr/eshell--omp-sync-vi-mode-h ()
    "Update the current Eshell prompt Vi mode bubble."
    (when (eq major-mode 'eshell-mode)
      (save-excursion
        (goto-char (point-max))
        (when-let* ((match (text-property-search-backward 'field 'prompt t))
                    (pos (text-property-any (prop-match-beginning match)
                                            (prop-match-end match)
                                            'fr/eshell-mode-marker t))
                    (mode (fr/eshell--omp-vi-mode))
                    (char (string-to-char mode)))
          (let ((inhibit-read-only t)
                (buffer-undo-list t))
            (unless (eql (char-after pos) char)
              (subst-char-in-region pos (1+ pos) (char-after pos) char t))
            (put-text-property pos (1+ pos) 'face
                               (list :foreground (fr/eshell--omp-vi-color mode)
                                     :background "#3C3836")))))))

  (add-hook! 'eshell-mode-hook :append #'fr/eshell--init-map-h)
  (add-hook! 'eshell-pre-command-hook :append #'fr/eshell--init-env-h)

  (when (modulep! :editor evil)
    (after! evil
      (dolist (hook '(evil-normal-state-entry-hook
                      evil-insert-state-entry-hook
                      evil-visual-state-entry-hook
                      evil-replace-state-entry-hook
                      evil-emacs-state-entry-hook))
        (add-hook hook #'fr/eshell--omp-sync-vi-mode-h))))

  (after! em-term
    (dolist (cmd '("btm" "btop" "cha" "yazi" "journalctl" "fzf" "tv" "hx" "helix"))
      (add-to-list 'eshell-visual-commands cmd))))

(when (modulep! :term eshell)
  (after! em-alias
    (setq +eshell-aliases nil)

    (setq eshell-command-aliases-list
          '(("q" "exit")
            ("e" "find-file $1")
            ("ee" "find-file-other-window $1")
            ("ed" "ediff $*")
            ("d" "dired $1")
            ("bd" "eshell-up $1")
            ("gg" "magit-status")
            ("cdp" "cd-to-project")
            ("c" "clear-scrollback")
            ("clear" "clear-scrollback")
            ("ip-pub" "curl -s ifconfig.me")
            ("ip-addr" "ip -o addr show | grep -oP 'inet6? \\K[^/]+'")))

    (defun fr/eshell-append-aliases (alist)
      (setq eshell-command-aliases-list
            (append eshell-command-aliases-list alist)))

    (when (executable-find "pb")
      (fr/eshell-append-aliases
       '(("pbd" "pb --provider dpaste $*")
         ("pbh" "pb --provider hastebin $*")
         ("pbx" "pb --provider xipe $*")
         ("pbt" "pb --provider termbin $*"))))

    (when (file-executable-p (expand-file-name "~/zapret/install.sh"))
      (fr/eshell-append-aliases
       '(("zapret-config" "$HOME/zapret/install.sh")
         ("zapret-utils" "$HOME/zapret/utils-zapret.sh"))))

    (when (executable-find "eza")
      (defcustom fr/eshell--eza-defaults "--group --group-directories-first"
        "Default flags for eza used by eshell aliases."
        :type 'string
        :group 'eshell)

      (fr/eshell-append-aliases
       `(("l"   ,(concat "eza -l " fr/eshell--eza-defaults " $*"))
         ("ll"  ,(concat "eza -la " fr/eshell--eza-defaults " $*"))
         ("lr"  ,(concat "eza -lR " fr/eshell--eza-defaults " $*"))
         ("llr" ,(concat "eza -laR " fr/eshell--eza-defaults " $*"))
         ("ls"  ,(concat "eza " fr/eshell--eza-defaults " $*")))))

    (when (executable-find "bc")
      (fr/eshell-append-aliases '(("bc" "bc -q $*"))))

    (when (executable-find "btm")
      (fr/eshell-append-aliases '(("btm" "btm -b --hide_avg_cpu $*"))))

    (when (executable-find "trans")
      (fr/eshell-append-aliases
       '(("t" "trans :ru $*")
         ("tt" "trans :en $*")
         ("tl" "trans :ru --shell --brief $*")
         ("ttl" "trans :en --shell --brief $*"))))

    (when (executable-find "fastfetch")
      (fr/eshell-append-aliases
       `(("f" "fastfetch $*")
         ("ff" ,(concat "fastfetch -c " (xdg-config-home) "/fastfetch/config-full.jsonc $*")))))

    (when (executable-find "wget")
      (fr/eshell-append-aliases
       '(("wget" "wget --hsts-file=$XDG_DATA_HOME/wget-hsts $*"))))

    (when (executable-find "yarn")
      (fr/eshell-append-aliases
       '(("yarn" "yarn --use-yarnrc $XDG_CONFIG_HOME/yarn/config $*"))))

    (when (executable-find "git")
      (fr/eshell-append-aliases '(("git" "git --no-pager $*"))))

    (when (executable-find "doom")
      (fr/eshell-append-aliases
       '(("dm" "doom $*")
         ("dms" "doom sync --aot $*")
         ("dmu" "doom upgrade -B --aot $*"))))

    (when (executable-find "yazi")
      (fr/eshell-append-aliases '(("y" "yazi $*"))))

    (when (executable-find "nvim")
      (fr/eshell-append-aliases
       '(("v" "nvim $*")
         ("vd" "nvim -d $*"))))

    (when (executable-find "chezmoi")
      (after! chezmoi
        (fr/eshell-append-aliases '(("cz-magit" "chezmoi-magit-status"))))
      (fr/eshell-append-aliases
       '(("cz"   "chezmoi $*")
         ("czs"  "chezmoi status $*")
         ("czd"  "chezmoi diff $*")
         ("cza"  "chezmoi apply $*"))))

    (when (executable-find "systemctl")
      (fr/eshell-append-aliases '(("sc" "systemctl $*")
                                  ("scu" "systemctl --user $*"))))

    (when (executable-find "speedtest-go")
      (fr/eshell-append-aliases '(("speedtest" "speedtest-go $*"))))

    (when (executable-find "arch-update")
      (fr/eshell-append-aliases
       '(("au"  "arch-update $*")
         ("aul" "arch-update -l $*")
         ("aun" "arch-update -n $*")
         ("aus" "arch-update -s $*"))))

    (when (executable-find "pacman")
      (fr/eshell-append-aliases
       `(("pacupg" "asroot pacman -Syu $*")
         ("pacin"  "asroot pacman -S $*")
         ("pacrem" "asroot pacman -Rns $*")
         ("pacreps" "pacman -Ss $*")
         ("paclocs" "pacman -Qs $*")
         ("paclst" "pacman -Qe $*")
         ("paclsta" "pacman -Qem | cut -d' ' -f1 | xargs expac --timefmt=\"%F %T\" \"[%l] \e[1;35m%n\e[0m \e[0;37m(%v)\e[0m\" | sort -k3")
         ("paclsorphans" "asroot pacman -Qdt $*")
         ("pacrmorphans" "pacman -Qtdq | xargs -r asroot pacman -Rs"))))

    (when (executable-find "yay")
      (fr/eshell-append-aliases
       `(("yaupg"  "yay -Syu $*")
         ("yain"   "yay -S $*")
         ("yarem"  "yay -Rns $*")
         ("yareps" "yay -Ss $*")
         ("yalst"  "yay -Qe $*")
         ("yalsta"  "yay -Qem | cut -d' ' -f1 | xargs expac --timefmt=\"%F %T\" \"[%l] \e[1;35m%n\e[0m \e[0;37m(%v)\e[0m\" | sort -k3"))))))

(use-package! eshell-atuin
  :when (and (modulep! :term eshell)
             (executable-find "atuin"))
  :hook (eshell-mode . eshell-atuin-mode)
  :config
  (when (modulep! :completion vertico)
    (setopt eshell-atuin-search-fields '(time duration command))
    (setopt eshell-atuin-history-format "%-160c %t + %d"))

  (defun fr/eshell-history (&optional arg)
    "Search eshell command history; by default use `+eshell/search-history'.
If called with a prefix argument, use `eshell-atuin-history' instead."
    (interactive "P")
    (if arg
        (eshell-atuin-history)
      (+eshell/search-history)))

  (map! :map eshell-mode-map
        :ni "C-r" #'fr/eshell-history
        (:localleader
         "s" #'fr/eshell-history)))

(when (modulep! :term ghostel)
  (setopt ghostel-module-directory (fr/native-module-directory "ghostel")
          ghostel-module-auto-install 'download)

  (after! ghostel
    (setopt ghostel-query-before-killing nil) ; Disable confirm before killing ghostel
    ;; Keep the mode line visible; Doom hides it in terminal buffers.
    (remove-hook! 'ghostel-mode-hook #'mode-line-invisible-mode)

    (add-to-list 'ghostel-eval-cmds '("magit-status-setup-buffer" magit-status-setup-buffer))
    (add-to-list 'ghostel-eval-cmds '("magit-status" magit-status))

    (map! :map ghostel-mode-map
          :ni "C-\\" #'ghostel--send-event
          :ni "C-K" #'ghostel-previous-prompt
          :ni "C-j" #'ghostel-next-prompt
          :i "C-/" #'+ghostel/toggle))

  (defun fr/ghostel-run (program &optional args on-exit)
    "Run PROGRAM with ARGS in a new Ghostel buffer.
ON-EXIT is called with no arguments after the process exits, while
the terminal buffer is still current."
    (require 'ghostel)
    (let ((buffer (generate-new-buffer (format "*%s*" program)))
          (directory default-directory))
      (with-current-buffer buffer
        (setq default-directory directory))
      (switch-to-buffer buffer)
      (ghostel-exec buffer program args)
      (when (buffer-live-p buffer)
        (with-current-buffer buffer
          (when on-exit
            (add-hook 'ghostel-exit-functions
                      (lambda (_buffer _event) (funcall on-exit))
                      nil t)
            (unless (process-live-p ghostel--process)
              (funcall on-exit)))))
      buffer))

  (defun fr/ghostel-yazi ()
    "Open yazi in a Ghostel buffer and visit the chosen files."
    (interactive)
    (let* ((chooser (make-temp-file "yazi-chooser-"))
           (start (or buffer-file-name default-directory))
           (default-directory (if (file-directory-p start)
                                  start
                                (file-name-directory start))))
      (fr/ghostel-run
       "yazi" (list start (concat "--chooser-file=" chooser))
       (lambda ()
         (unwind-protect
             (when (file-exists-p chooser)
               (with-temp-buffer
                 (insert-file-contents chooser)
                 (dolist (destination (string-lines (buffer-string) t))
                   (find-file destination))))
           (ignore-errors (delete-file chooser)))))))

  (map! :leader
        (:prefix "f"
         :desc "Open directory in yazi" "m" #'fr/ghostel-yazi))

  (map! :desc "Toggle ghostel popup" :n "C-/" #'+ghostel/toggle))

(when (modulep! :os tty)
  (use-package! kitty-graphics
    :demand t
    :config
    ;; libsixel's img2sixel emits no data on this system, so force
    ;; ImageMagick 7 for Sixel encoding.
    (setopt kitty-graphics-shr-scale 'fit)
    (setopt kitty-graphics-sixel-encoder-program "magick")
    (kitty-graphics-setup)))

(defun fr/clipboard-owned-p ()
  "Return non-nil when Emacs owns the clipboard."
  (and (fboundp 'gui-backend-selection-owner-p)
       (gui-backend-selection-owner-p 'CLIPBOARD)))

(when (modulep! :os tty)
  ;; Doom's tty clipboard init enables xclip-mode, which does not reach
  ;; the Wayland clipboard from a daemon tty frame.  OSC 52 goes straight
  ;; to the terminal instead.
  (remove-hook 'tty-setup-hook #'doom-init-clipboard-in-tty-emacs-h)

  (defun fr/tty-osc52-cut (text &rest _)
    "Save TEXT to the clipboard, using OSC 52 in tty frames."
    (let ((frame (selected-frame)))
      (if (display-graphic-p frame)
          (gui-select-text text)
        (when select-enable-clipboard
          (send-string-to-terminal
           (format "\e]52;c;%s\a"
                   (base64-encode-string
                    (encode-coding-string text 'utf-8)
                    t))
           frame)))))

  (setq interprogram-cut-function #'fr/tty-osc52-cut)

  ;; Reading an OSC 52 reply would mean competing with kkp for tty input,
  ;; so paste uses the Wayland clipboard directly.
  (defun fr/wl-clipboard-text ()
    "Return text from the Wayland clipboard, or nil.
Do not call this while Emacs owns the clipboard; check
`fr/clipboard-owned-p' first to avoid a deadlock."
    (when (executable-find "wl-paste")
      (with-temp-buffer
        (when (zerop (call-process "wl-paste" nil t nil
                                   "--no-newline" "--type" "text"))
          (let ((text (buffer-string)))
            (unless (string-empty-p text)
              text))))))

  (defun fr/clipboard-paste ()
    "Return clipboard text, or nil when it should come from the kill ring.
Return nil when Emacs owns the clipboard or when the text matches the
top of the kill ring, so callers preserve text properties such as the
Evil yank type."
    (unless (fr/clipboard-owned-p)
      (let ((text (or (fr/wl-clipboard-text)
                      (and (display-graphic-p (selected-frame))
                           (or (and (fboundp 'gui-get-selection)
                                    (or (gui-get-selection 'CLIPBOARD 'UTF8_STRING)
                                        (gui-get-selection 'CLIPBOARD 'STRING)))
                               (and (fboundp 'x-get-clipboard)
                                    (x-get-clipboard)))))))
        (unless (and text kill-ring (string= text (car kill-ring)))
          text))))

  (setq interprogram-paste-function #'fr/clipboard-paste))

(setopt epg-gpg-home-directory (getenv "GNUPGHOME")) ;; Respect XDG Base Directory Specification
(setq epa-file-encrypt-to '("62AC23D90D0FF74BBF6CB3B9FD0E948816D7FF43")) ;; Personal PGP Key Fingerprint
(setopt plstore-encrypt-to '("62AC23D90D0FF74BBF6CB3B9FD0E948816D7FF43")) ;; Personal PGP Key Fingerprint

(setq epa-armor t) ;; Use ASCII Armor for encryption
(setopt epa-file-name-regexp "\\.\\(gpg\\|asc\\)\\(~\\|\\.~[0-9]+~\\)?\\'") ;; Support auto encrypt/decrypt for .gpg and .asc files

(when (modulep! :config default)
  (after! xdg
    ;; Override Doom's default auth-sources.
    (setopt auth-sources (list (concat (xdg-config-home) "/authinfo")
                               (file-name-concat doom-profile-state-dir "authinfo.gpg")))))

(when (modulep! :config default +gnupg)
  ;; Use Emacs as front-end for pinentry
  (use-package! pinentry
    :hook (doom-after-init . pinentry-start)))

(when (modulep! :tools pass)
  ;; INFO: Do not backup gopass files.
  (when (executable-find "gopass")
    (setopt backup-enable-predicate
            (lambda (name)
              (if (string-match-p "/dev/shm/gopass" name)
                  nil
                (normal-backup-enable-predicate name)))))

  (use-package! password-store
    :config
    (when (executable-find "gopass")
      (setq password-store-executable (executable-find "gopass"))))

  (use-package! pass
    :config
    (setopt pass-show-keybindings nil)

    (set-popup-rule! "^\\*Password-Store"
      :actions '(fr/+popup-display-dynamic-side)
      :slot 20 :height 0.5 :width 0.5 :select t :quit nil)
    (set-popup-rule! '(major-mode . pass-view-mode)
      :actions '(fr/+popup-display-dynamic-side)
      :slot 20 :height 0.5 :width 0.5 :select t :quit t :ttl 0)

    ;; Prevent persp from displaying the file in the selected window before
    ;; `find-file' hands it to `display-buffer'.
    (when (modulep! :ui workspaces)
      (setq-hook! 'pass-view-mode-hook
        persp-add-buffer-on-find-file nil))

    (+popup-cleanup-rules-h)

    (map! :map pass-view-mode-map
          :n "t" #'pass-view-toggle-password
          :n "c" #'pass-view-copy-password
          :n "C" #'pass-view-copy-token
          :n "Q" #'pass-view-qrcode
          :n "q" #'+popup/close))

  (map! :leader
        (:prefix "s"
         "P" nil))

  (map! :leader
        (:prefix "A"
         :desc "Pass" "p" #'pass)
        (:prefix "s"
         (:prefix "P"
          :desc "Username" "u" #'+pass/copy-user
          :desc "Password" "p" #'+pass/consult))))

(setopt gnutls-verify-error t) ; Prompts user if there are certificate issues
(setopt tls-checktrust t)      ; Ensure SSL/TLS connections undergo trust verification
