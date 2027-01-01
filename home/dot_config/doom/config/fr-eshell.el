;;; config/fr-eshell.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :term eshell)
  (after! eshell
    (setopt eshell-history-size 10000)
    (setopt eshell-buffer-maximum-lines 10000)
    (add-hook! 'eshell-output-filter-functions :append #'eshell-truncate-buffer)
    (setopt eshell-banner-message "")     ; Disable top banner message
    (setopt eshell-highlight-prompt nil)
    (setopt eshell-prompt-function #'fr/eshell-prompt-function)
    (setopt eshell-prompt-regexp "^\\[[NIVR?]\\]\\(?: \\[[0-9]+\\]\\)? ")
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
    "Set `TERM` in the Eshell process environment."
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

  (defconst fr/eshell--omp-interactive-commands
    '("nvim" "vim" "vi" "nano" "emacs" "emacsclient"
      "btm" "btop" "yazi" "yy" "hx" "helix"
      "less" "man" "fzf" "tv" "journalctl" "cha")
    "Commands whose interactive run time is not meaningful.")

  (defconst fr/eshell--omp-git-options-with-value
    '("-C" "-c" "--git-dir" "--work-tree" "--namespace" "--exec-path"
      "--super-prefix")
    "Git global options that consume the following argument.")

  (defconst fr/eshell--omp-git-interactive-subcommands
    '("log" "diff" "show" "commit" "mergetool" "difftool")
    "Git subcommands that wait for the user in a pager or editor.")

  (defconst fr/eshell--omp-right-marker "\uE000"
    "Right-side split marker in an Oh My Posh top prompt line.")

  (defvar-local fr/eshell--omp-top-groups nil
    "Cons of the canonical left and right top prompt groups.")

  (defvar-local fr/eshell--omp-command-start nil
    "Start time of the current Eshell command, or nil.")

  (defvar-local fr/eshell--omp-last-command-duration nil
    "Duration in seconds of the last Eshell command, or nil.")

  (defvar fr/eshell--omp-warned nil
    "Non-nil once an Oh My Posh failure has been reported.")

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

  (defun fr/eshell--omp-flatten-args (args)
    "Flatten nested Eshell ARGS into a list of strings."
    (cond
     ((null args) nil)
     ((consp args)
      (append (fr/eshell--omp-flatten-args (car args))
              (fr/eshell--omp-flatten-args (cdr args))))
     ((stringp args) (list (substring-no-properties args)))
     (t (list (format "%s" args)))))

  (defun fr/eshell--omp-git-interactive-p (args)
    "Return non-nil when Eshell git ARGS invoke an interactive subcommand."
    (let ((tokens (fr/eshell--omp-flatten-args args))
          subcommand)
      (while (and tokens (not subcommand))
        (let ((token (pop tokens)))
          (cond
           ((member token fr/eshell--omp-git-options-with-value)
            (pop tokens))
           ((string-prefix-p "-" token) nil)
           (t (setq subcommand token)))))
      (cond
       ((member subcommand fr/eshell--omp-git-interactive-subcommands) t)
       ((equal subcommand "rebase")
        (and (cl-some (lambda (arg)
                        (member arg '("-i" "--interactive")))
                      tokens)
             t))
       ((equal subcommand "add")
        (and (cl-some (lambda (arg)
                        (member arg '("-p" "--patch")))
                      tokens)
             t)))))

  (defun fr/eshell--omp-interactive-command-p (command args)
    "Return non-nil when COMMAND with ARGS is an interactive command."
    (when (stringp command)
      (let* ((name (file-name-nondirectory
                    (substring-no-properties command)))
             (tokens (fr/eshell--omp-flatten-args args))
             (visual-commands (bound-and-true-p eshell-visual-commands))
             (visual-subcommands (bound-and-true-p eshell-visual-subcommands))
             (visual-options (bound-and-true-p eshell-visual-options)))
        (or (member name fr/eshell--omp-interactive-commands)
            (member name visual-commands)
            (member (car tokens) (cdr (assoc name visual-subcommands)))
            (cl-intersection tokens
                             (cdr (assoc name visual-options))
                             :test #'string=)
            (and (string= name "git")
                 (fr/eshell--omp-git-interactive-p args))))))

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
                               (if (and (listp face)
                                        (cl-every (lambda (item)
                                                    (and (listp item)
                                                         (keywordp (car item))))
                                                  face))
                                   (apply #'append face)
                                 face)
                               result)
            (remove-list-of-text-properties pos next '(font-lock-face) result))
          (setq pos next)))
      result))

  (defun fr/eshell--omp-fallback ()
    "Return a plain Eshell prompt when Oh My Posh is unavailable."
    (concat (abbreviate-file-name default-directory) " "))

  (defun fr/eshell--omp-window-width (&optional window)
    "Return the width in columns of WINDOW or the current buffer window."
    (window-width (if (windowp window)
                      window
                    (get-buffer-window (current-buffer) t))))

  (defun fr/eshell--omp-split-top (line)
    "Split top LINE at the right-side marker into its two groups."
    (let ((marker (string-match fr/eshell--omp-right-marker line)))
      (when marker
        (let ((left (substring line 0 marker))
              (right (substring line (1+ marker)))
              (offset 0))
          (while (and (< offset (length right))
                      (eq (aref right offset) ?\s))
            (setq offset (1+ offset)))
          (cons left (substring right offset))))))

  (defun fr/eshell--omp-justify-groups (groups width)
    "Fit GROUPS within WIDTH columns."
    (let* ((left (car groups))
           (right (cdr groups))
           (left-width (string-width left))
           (right-width (string-width right)))
      (cond
       ((<= (+ left-width right-width 1) width)
        (concat left
                (propertize
                 " " 'display
                 `(space :align-to
                         (- right (,right-width . width))))
                right))
       ((<= left-width width)
        left)
       (t
        (truncate-string-to-width left width nil nil "…")))))

  (defun fr/eshell--omp-warn (format-string &rest args)
    "Report an Oh My Posh failure once from FORMAT-STRING and ARGS."
    (unless fr/eshell--omp-warned
      (setq fr/eshell--omp-warned t)
      (display-warning 'eshell
                       (apply #'format format-string args)
                       :warning))
    nil)

  (defun fr/eshell--omp-render (status)
    "Render the Oh My Posh prompt for STATUS, or return nil on failure."
    (when (not (file-remote-p default-directory))
      (cond
       ((not (executable-find "oh-my-posh"))
        (fr/eshell--omp-warn "Oh My Posh executable not found"))
       ((not (file-readable-p fr/eshell-omp-theme-file))
        (fr/eshell--omp-warn "Oh My Posh theme is not readable: %s"
                             fr/eshell-omp-theme-file))
       (t
        (setq-local fr/eshell--omp-top-groups nil)
        (let* ((buffer (current-buffer))
               (width (fr/eshell--omp-window-width))
               (mode (fr/eshell--omp-vi-mode))
               (duration (max 0 (round (* 1000
                                          (or fr/eshell--omp-last-command-duration
                                              0)))))
               (jobs (cl-count-if
                      #'cdr
                      (and (boundp 'eshell-process-list)
                           (symbol-value 'eshell-process-list))))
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
                           "--execution-time" (number-to-string duration)
                           "--job-count" (number-to-string jobs)
                           "--terminal-width" (number-to-string width))))
          (with-temp-buffer
            (let* ((coding-system-for-read 'utf-8-unix)
                   (exit-code (ignore-errors
                                (apply #'call-process
                                       "oh-my-posh" nil t nil args))))
              (if (not (eql 0 exit-code))
                  (fr/eshell--omp-warn
                   "Oh My Posh failed to render the prompt%s"
                   (if exit-code
                       (format " (exit status %s)" exit-code)
                     ""))
                (let ((output (fr/eshell--omp-ansi (buffer-string))))
                  (when (string-suffix-p "\n" output)
                    (setq output (substring output 0 -1)))
                  (cond
                   ((string-empty-p output)
                    (fr/eshell--omp-warn
                     "Oh My Posh returned an empty prompt"))
                   (t
                    (let ((nl (string-match "\n" output)))
                      (when nl
                        (let* ((top (substring output 0 nl))
                               (groups (fr/eshell--omp-split-top top)))
                          (setq output
                                (concat (if groups
                                            (fr/eshell--omp-justify-groups
                                             groups width)
                                          top)
                                        (substring output nl)))
                          (with-current-buffer buffer
                            (setq-local fr/eshell--omp-top-groups groups)))))
                    (let ((last-line (or (string-match "\n[^\n]*\\'" output)
                                         -1)))
                      ;; The theme renders the bottom line as "[<mode>] ...".
                      (when (and (>= last-line 0)
                                 (< (1+ last-line) (length output))
                                 (eq (aref output (1+ last-line)) ?\[))
                        (let ((mode-pos (+ last-line 2)))
                          (when (< mode-pos (length output))
                            (put-text-property mode-pos (1+ mode-pos)
                                               'fr/eshell-mode-marker
                                               t output)
                            (put-text-property
                             mode-pos (1+ mode-pos) 'face
                             (list :foreground (fr/eshell--omp-vi-color mode))
                             output)))))
                    output)))))))))))

  (defun fr/eshell-prompt-function ()
    "Return the two-line Eshell prompt rendered by Oh My Posh."
    (let* ((status (or eshell-last-command-status 0))
           (rendered (fr/eshell--omp-render status))
           (prompt (or rendered
                       (progn
                         (setq-local fr/eshell--omp-top-groups nil)
                         (fr/eshell--omp-fallback)))))
      (add-text-properties 0 (length prompt)
                           '(read-only t rear-nonsticky (read-only))
                           prompt)
      prompt))

  (defun fr/eshell--omp-refit-h (&optional window)
    "Refit the current Eshell prompt for WINDOW or its current window."
    (when (and (eq major-mode 'eshell-mode)
               fr/eshell--omp-top-groups)
      (save-excursion
        (goto-char (point-max))
        (when-let* ((match (text-property-search-backward 'field 'prompt t))
                    (start (prop-match-beginning match))
                    (end (prop-match-end match)))
          (goto-char start)
          (when (search-forward "\n" end t)
            (let* ((top-end (1- (point)))
                   (new-top (fr/eshell--omp-justify-groups
                             fr/eshell--omp-top-groups
                             (fr/eshell--omp-window-width window)))
                   (old-top (buffer-substring-no-properties start top-end)))
              (unless (equal old-top (substring-no-properties new-top))
                (let ((inhibit-read-only t)
                      (buffer-undo-list t)
                      (inhibit-modification-hooks t))
                  (delete-region start top-end)
                  (goto-char start)
                  (insert new-top)
                  (add-text-properties
                   start (+ start (length new-top))
                   '(front-sticky (field)
                     field prompt
                     read-only t
                     rear-nonsticky (read-only field)))))))))))

  (defun fr/eshell--init-refit-h ()
    "Add prompt refitting hooks to the current Eshell buffer."
    (add-hook 'window-size-change-functions #'fr/eshell--omp-refit-h nil t))

  (defun fr/eshell--omp-start-command-h ()
    "Record the start time of the current Eshell command."
    (setq fr/eshell--omp-command-start (float-time)))

  (defun fr/eshell--omp-finish-command-h ()
    "Record the duration of the last Eshell command."
    (when fr/eshell--omp-command-start
      (let ((command (and (boundp 'eshell-last-command-name)
                          (symbol-value 'eshell-last-command-name)))
            (args (and (boundp 'eshell-last-arguments)
                       (symbol-value 'eshell-last-arguments))))
        (if (and command
                 (fr/eshell--omp-interactive-command-p command args))
            (setq fr/eshell--omp-last-command-duration nil)
          (setq fr/eshell--omp-last-command-duration
                (max 0 (- (float-time) fr/eshell--omp-command-start)))))
      (setq fr/eshell--omp-command-start nil)))

  (defun fr/eshell--init-timer-h ()
    "Add Oh My Posh command timing hooks to the current Eshell buffer."
    (add-hook 'eshell-pre-command-hook #'fr/eshell--omp-start-command-h nil t)
    (add-hook 'eshell-post-command-hook #'fr/eshell--omp-finish-command-h -10 t))

  (defun fr/eshell--omp-sync-vi-mode-h ()
    "Update the current Eshell prompt Vi mode indicator."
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
                               (list :foreground (fr/eshell--omp-vi-color mode))))))))

  (add-hook! 'eshell-mode-hook :append #'fr/eshell--init-map-h)
  (add-hook! 'eshell-mode-hook :append #'fr/eshell--init-refit-h)
  (add-hook! 'eshell-mode-hook :append #'fr/eshell--init-timer-h)
  (add-hook 'text-scale-mode-hook #'fr/eshell--omp-refit-h)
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
