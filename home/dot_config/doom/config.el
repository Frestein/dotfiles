;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

(when (not (modulep! :ui doom-dashboard))
  (setopt inhibit-startup-screen t)
  (setopt inhibit-startup-message t)
  (setopt inhibit-startup-echo-area-message (user-login-name))
  (setopt initial-scratch-message "")
  (setopt initial-buffer-choice (lambda () (eshell "γνῶθι σεαυτόν"))))

(setopt doom-theme 'doom-gruvbox)

(custom-theme-set-faces! 'doom-gruvbox
  `(mode-line :background ,(doom-color 'base3) :foreground ,(doom-color 'modeline-fg)))

(setopt doom-font                (font-spec :family "Maple Mono NF" :size 14))
(setopt doom-variable-pitch-font (font-spec :family "Noto Sans" :size 14))
(setopt doom-serif-font          (font-spec :family "Noto Serif" :size 14))
(setopt doom-emoji-font          (font-spec :family "Twemoji" :size 14))

(setq doom-big-font-increment 8)

(setopt doom-symbol-font doom-font)
(setopt doom-symbol-fallback-font-families
        '("Twemoji"
          "Noto Color Emoji"
          "Noto Sans Symbols"
          "Noto Sans Symbols 2"
          "Noto Sans Math"
          "DejaVu Sans"
          "Symbola"
          "JoyPixels"
          "Source Code Pro"
          "Segoe UI Symbol"))

(when (modulep! :app telega)
  (after! telega
    (setopt telega-emoji-font-family "Twemoji")))

(when (modulep! :ui unicode)
  (after! unicode-fonts
    (setopt unicode-fonts-fallback-font-list doom-symbol-fallback-font-families)

    ;; Doom prepends `doom-symbol-font' to every block after this config runs,
    ;; so reorder the fonts just before the fontset is built.
    (defadvice! fr/unicode-prefer-twemoji-a (&rest _)
      "Put Twemoji ahead of the default symbol font in emoji Unicode blocks."
      :before #'unicode-fonts-setup
      (dolist (block '("Miscellaneous Symbols"
                       "Dingbats"
                       "Emoticons"
                       "Transport and Map Symbols"
                       "Geometric Shapes Extended"
                       "Miscellaneous Symbols and Pictographs"
                       "Miscellaneous Symbols and Arrows"
                       "Enclosed Alphanumeric Supplement"
                       "Supplemental Symbols and Pictographs"
                       "Symbols and Pictographs Extended-A"))
        (when-let* ((entry (assoc block unicode-fonts-block-font-mapping)))
          (setf (cadr entry)
                (cons "Twemoji" (remove "Twemoji" (cadr entry)))))))))

(when (modulep! :ui ligatures)
  (after! ligature
    ;; Arrow operators
    (defvar +ligature-arrows
      '("<-" "->" "<--" "-->" "--->" "<---" "->>" "<<-" "<->" "<=>" "=>" "==>" "<=="
        "<==>" "<-->" "<---->" "<===>" "<====>" ">->" "<-<" "|->" "<-|" "~>" "<~"
        "~~>" "<~~" "<~>" "-~" "~-" ">=>" "<=<" ">>-" "-<<" ">-" ">--" "--<" "->-" ">-"
        ">->" "<-<" "|->" "<-|" "~>" "<~" "~~>" "<~~" "<~>" "-~" "~-" ">=>" "<=<"))

    ;; Extra/long arrows
    (defvar +ligature-arrows-extra
      '("=======" "-------" "~~~~~~~" "<==>" "<===>" "<====>" "<<==" "==>>" "<<==>>"
        "|->" "<-|" ">>->" "<<-<<" ">>=>" "<=<<" ">>=>" "<-<<" "|=>" "<=|" "=>>"
        "<<=" "=<<" "=>=" "=<=" ">-" "-<" ">--" "--<" ">---" "<---" "----" "-----"
        "------" "=======" ">>>>" "<<<<" ">>>" "<<<" ">>" "<<"))

    ;; C-like operators
    (defvar +ligature-c-like
      '("<<" "<<<" ">>" ">>>" "&&" "&&&" "||" "++" "+++" "--" "---" "/*" "*/" "//" "///"
        "!=" "!==" "===" "==" ">=" "<=" "|=" "^=" "&=" "+=" "-=" "*=" "/=" "%=" "??" "???"
        "?." "::" ":::" "##" "#?" "#!" "#:" "#=" "#_" "#__" "#_(" "..." ".." ".=" "->"
        "<:" ":>" "<%" "%>" "<:" ":>" "<::" "::>" "##" "#@" "#$" "#!" "#:" "#=" "#_"
        "#__" "#_(" "]#" "#######" "0xA12 0x56 1920x1080"))

    ;; HTML/XML specific
    (defvar +ligature-html
      '("</" "/>" "</>" "<!--" "<!---->" "<#--" "{{--" "{{!--" "--}}"))

    ;; Brackets and similar constructs
    (defvar +ligature-brackets
      '("{{" "}}" "{|" "|}" "[|" "|]" "<|" "|>" "<|>" "<||" "||>" "<|||" "|||>" "_|_"
        "<!" "<?" "?>" "<%" "%>" "<:" ":>" "<=" "=>"))

    ;; Lisp-specific (comments, reader macros)
    (defvar +ligature-lisp
      '(";;" ";;;" "#;" "#!" "#:" "#=" "#_" "#__" "#_(" "#?" "#!" "#:" "#="))

    ;; Markdown headings and separators
    (defvar +ligature-markdown
      '("##" "###" "####" "#####" "######" "--" "---" "----" "-----" "------"))

    ;; Logging markers and special comments
    (defvar +ligature-log
      '("[TRACE]" "[DEBUG]" "[INFO]" "[WARN]" "[ERROR]" "[FATAL]" "[TODO]" "[FIXME]"
        "[NOTE]" "[HACK]" "[MARK]" "[EROR]" "[WARNING]" "todo))" "fixme))"))

    ;; Functional programming operators
    (defvar +ligature-functional
      '("::" ":::" "=>" "=>>" "<=<" ">=>" "<|>" "|>" "<|" "<$>" "<$" "$>" "<*>" "<*" "*>"
        "<~>" "~~" "~-" "~@" "~~~~~~~" "\\/" "/\\" "|-" "-|" "%%" "<~" "~>" "<~>" "-~" "~-"
        "=:" ":=" ":=:" "=:=" "<." "<.>" ".>" "+*" "=*" "(*" "*)"))

    ;; Common letter ligatures
    (defvar +ligature-letters
      '("ff" "tt" "ll" "Cl" "al" "cl" "el" "il" "tl" "ul" "xl" "all" "ell" "ill" "ull"
        "Fl" "Tl" "fi" "fj" "fl" "ft" "www"))

    ;; Global letter ligatures
    (ligature-set-ligatures 't +ligature-letters)

    ;; Programming modes
    (ligature-set-ligatures
     '(prog-mode conf-mode)
     `(,@+ligature-arrows
       ,@+ligature-arrows-extra
       ,@+ligature-c-like
       ,@+ligature-html
       ,@+ligature-brackets
       ,@+ligature-lisp
       ,@+ligature-functional
       ,@+ligature-log))

    ;; Text modes
    (ligature-set-ligatures
     '(text-mode markdown-mode markdown-ts-mode gfm-mode)
     `(,@+ligature-arrows
       ,@+ligature-arrows-extra
       ,@+ligature-markdown))

    ;; JavaScript / TypeScript / PHP
    (ligature-set-ligatures
     '(js-mode typescript-mode typescript-ts-mode php-ts-mode php-mode)
     `(,@+ligature-arrows
       ,@+ligature-arrows-extra
       ,@+ligature-c-like
       ,@+ligature-html
       ,@+ligature-brackets
       ,@+ligature-functional
       ,@+ligature-log))

    ;; C-like language modes
    (ligature-set-ligatures
     '(c-mode c++-mode java-mode java-ts-mode csharp-mode csharp-ts-mode
       rust-mode rust-ts-mode go-mode go-ts-mode zig-mode zig-ts-mode)
     `(,@+ligature-arrows
       ,@+ligature-arrows-extra
       ,@+ligature-c-like
       ,@+ligature-brackets
       ,@+ligature-functional
       ,@+ligature-log))

    ;; Lisp modes
    (ligature-set-ligatures
     '(emacs-lisp-mode lisp-mode lisp-data-mode common-lisp-mode
       hy-mode scheme-mode geiser-mode)
     `(,@+ligature-arrows
       ,@+ligature-arrows-extra
       ,@+ligature-lisp
       ,@+ligature-functional))

    ;; Functional languages
    (ligature-set-ligatures
     '(haskell-mode haskell-ts-mode elm-mode elm-ts-mode purescript-mode
       purescript-ts-mode ml-mode caml-mode tuareg-mode fsharp-mode fstar-mode
       fsharp-ts-mode dafny-mode swift-mode coq-mode idris-mode)
     `(,@+ligature-arrows
       ,@+ligature-arrows-extra
       ,@+ligature-functional
       ,@+ligature-brackets
       ,@+ligature-log))

    ;; HTML/XML modes
    (ligature-set-ligatures
     '(html-mode nxml-mode)
     `(,@+ligature-arrows
       ,@+ligature-arrows-extra
       ,@+ligature-html
       ,@+ligature-brackets
       ,@+ligature-log))))

(custom-set-faces!
  '((font-lock-comment-face font-lock-keyword-face) :slant italic))

(setq doom-reload-command
      (format "%s sync -B -e --aot"
              ;; INFO: /usr/bin/env doesn't exist on Android
              (if (featurep :system 'android)
                  "sh %s"
                "%s")))

(defun fr/current-emacs-is-systemd-service-p ()
  "Check if current Emacs process is started by a systemd user service."
  (let* ((ppid (string-to-number
                (shell-command-to-string
                 (format "ps -o ppid= -p %d" (emacs-pid)))))
         (ppid-cmd (shell-command-to-string
                    (format "ps -o args= -p %d" ppid))))
    (string-match-p "systemd --user" ppid-cmd)))

(defadvice! doom/restart-systemd ()
  "Restart Emacs (use systemd if current process is from a service)."
  :override #'doom/restart
  (interactive)
  (if (fr/current-emacs-is-systemd-service-p)
      (start-process "systemd-restart" nil "systemctl" "--user" "restart" "emacs")
    (unless (fboundp 'restart-emacs)
      (user-error "Cannot restart Emacs 28 or older"))
    (restart-emacs)))

(require 'user-identity)

(setopt holiday-general-holidays nil)
(setopt holiday-christian-holidays nil)
(setopt holiday-hebrew-holidays nil)
(setopt holiday-islamic-holidays nil)
(setopt holiday-bahai-holidays nil)
(setopt holiday-oriental-holidays nil)
(setopt holiday-solar-holidays nil)
(setopt holiday-other-holidays
        '((holiday-fixed 1 1 "New Year's Day")
          (holiday-fixed 2 22 "Birthday")
          (holiday-fixed 11 19 "International Men's Day")))
(setopt calendar-holidays holiday-other-holidays)

;;; Emacs

(defun fr/toggle-echo-area-messages ()
  "Toggle the log of recent echo-area messages: the `*Messages*' buffer.
The number of messages retained in that buffer is specified by
the variable `message-log-max'."
  (interactive)
  (if-let* ((win (get-buffer-window (messages-buffer))))
      (quit-window nil win)
    (view-echo-area-messages)))

(when (modulep! :editor evil)
  (after! evil
    (defun fr/evil-insert-after-action (&rest _)
      (run-with-timer 0.01 nil #'evil-insert-state))))

;;; Doom

;; ui/popup

(defun fr/+popup-display-dynamic-side (buffer alist)
  "Display popup BUFFER in a side window, choosing side based on frame width."
  (display-buffer-in-side-window
   buffer (cons `(side . ,(if (>= (frame-width) 120) 'right 'bottom))
                alist)))

(defmacro fr/ignore-args (fn)
  "Return a function that ignores its arguments and calls FN."
  `(lambda (&rest _)
     (funcall ,fn)))

;; Increase how much is read from processes in a single chunk
(setq read-process-output-max (* 4 1024 1024))

(setq process-adaptive-read-buffering nil)

;; Don't ping things that look like domain names.
(setopt ffap-machine-p-known 'reject)

(defconst fr/native-module-root
  (file-name-as-directory (doom-data-dir "native-modules"))
  "Root directory for locally built native modules.")

(defun fr/native-module-directory (name)
  "Return the directory for native module NAME.
The returned path ends with a directory separator."
  (file-name-as-directory
   (expand-file-name name fr/native-module-root)))

(defun fr/native-module-source-directory (local-repo)
  "Return the straight source repository directory for LOCAL-REPO.
Avoid straight's own helpers, which may not be loaded in a fresh
session."
  (file-name-as-directory
   (expand-file-name (concat "straight/repos/" local-repo)
                     (or (bound-and-true-p straight-base-dir)
                         doom-local-dir))))

(defun fr/native-module-pkg-version (package)
  "Return the version of PACKAGE reported by pkg-config.
Return \"unknown\" if pkg-config is unavailable or the package is
not found."
  (let ((default-directory "/")
        (version (ignore-errors
                   (car (process-lines "pkg-config" "--modversion" package)))))
    (if (and version (not (string-empty-p version)))
        version
      "unknown")))

(defun fr/native-module-source-fingerprint (directory &optional entries)
  "Return a hash of source files in DIRECTORY.
If ENTRIES is non-nil, hash only the listed relative files or
directories.  File names and contents are hashed in sorted order."
  (let* ((directory (file-name-as-directory (expand-file-name directory)))
         (entries (or entries '(".")))
         (files
          (sort
           (delete-dups
            (apply #'append
                   (mapcar
                    (lambda (entry)
                      (let ((path (expand-file-name entry directory)))
                        (cond
                         ((file-regular-p path) (list path))
                         ((file-directory-p path)
                          (directory-files-recursively path ""))
                         (t nil))))
                    entries)))
           #'string<))
         (buffer (generate-new-buffer " *fr-native-module-fingerprint*")))
    (unwind-protect
        (with-current-buffer buffer
          (set-buffer-multibyte nil)
          (dolist (file files)
            (insert (file-relative-name file directory) "\0")
            (insert-file-contents-literally file)
            (insert "\0"))
          (secure-hash 'sha256 (current-buffer)))
      (kill-buffer buffer))))

(defun fr/native-module-stamp-file (directory)
  "Return the build stamp file path in DIRECTORY."
  (expand-file-name "build.stamp" directory))

(defun fr/native-module-read-stamp (directory)
  "Return the build stamp stored in DIRECTORY, or nil if missing."
  (let ((file (fr/native-module-stamp-file directory)))
    (when (file-readable-p file)
      (with-temp-buffer
        (insert-file-contents file)
        (buffer-string)))))

(defun fr/native-module-write-stamp (directory value)
  "Write build stamp VALUE into DIRECTORY atomically."
  (let* ((directory (file-name-as-directory (expand-file-name directory)))
         (file (fr/native-module-stamp-file directory)))
    (make-directory directory t)
    (let ((temp-file (make-temp-file
                      (expand-file-name "build.stamp." directory))))
      (unwind-protect
          (progn
            (write-region value nil temp-file nil 'silent)
            (rename-file temp-file file t))
        (when (file-exists-p temp-file)
          (delete-file temp-file))))))

(defun fr/native-module-stamp-matches-p (directory value)
  "Return non-nil if DIRECTORY's build stamp equals VALUE."
  (equal (fr/native-module-read-stamp directory) value))

(use-package! xdg
  :demand t)

(setopt shell-file-name (executable-find "bash"))

(when (executable-find "fish")
  (setopt explicit-shell-file-name (executable-find "fish")))

(when (modulep! :term eshell)
  (after! eshell
    (setopt eshell-history-size 10000)
    (setopt eshell-buffer-maximum-lines 10000)
    (setopt eshell-banner-message "")     ; Disable top banner message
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

  (add-hook! 'eshell-mode-hook :append #'fr/eshell--init-map-h)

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

    (when (modulep! :tools chezmoi)
      (add-to-list 'ghostel-eval-cmds '("chezmoi-magit-status" chezmoi-magit-status)))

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

  (after! ghostel-compile
    (when (modulep! :editor ripgrep)
      (add-to-list 'ghostel-compile-global-mode-excluded-modes 'rg-mode))))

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
          :n "q" #'+popup/close)))

(setopt gnutls-verify-error t) ; Prompts user if there are certificate issues
(setopt tls-checktrust t)      ; Ensure SSL/TLS connections undergo trust verification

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

    (when (modulep! :tools trashed)
      (map! :map dired-mode-map
            :n "gt" #'trashed))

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

  ;; Ensure this loads after evil-collection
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
          :n "yc" #'fr/dirvish-copy-file-content)))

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

;; Skip buffers visible on any frame
(setopt switch-to-prev-buffer-skip
        (lambda (_window buffer _bury-or-kill)
          "Non-nil if BUFFER is shown on any visible frame."
          (get-buffer-window buffer 'visible)))

(setopt default-input-method "russian-computer")
(setopt calendar-week-start-day 1)
(setopt display-line-numbers-type 'relative)
(setopt confirm-kill-emacs nil)
(setopt recentf-max-saved-items 500)

(when (modulep! :editor word-wrap)
  (+global-word-wrap-mode 1))

;; Move to the last line on M-> not beyond it
(defun fr/end-of-buffer-dwim (&rest _)
  "If current line is empty, move to previous line."
  (when (looking-at-p "^$")
    (previous-line)))

(advice-add #'end-of-buffer :after #'fr/end-of-buffer-dwim)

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

(when (and (modulep! :editor evil)
           (modulep! :editor cycle-at-point))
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
          (fr/cycle-case -1))))))

(when (modulep! :editor evil)
  (after! evil-snipe
    (when (modulep! :app telega)
      (dolist (mode '(telega-root-mode telega-chat-mode telega-chatbuf-mode))
        (unless (memq mode evil-snipe-disabled-modes)
          (push mode evil-snipe-disabled-modes))))))

(setopt which-key-idle-delay 0.2)
(setopt which-key-idle-secondary-delay 0.0)
(setopt which-key-separator " ➜ ")
(setopt which-key-ellipsis "…")
(setopt which-key-max-description-length 40)

;; BUG: https://github.com/justbur/emacs-which-key/issues/345
;; (setopt which-key-show-operator-state-maps t)

(global-set-key [remap delete-frame] #'delete-frame) ; Unbind doom/delete-frame-with-prompt

(map! :n "C-a" #'fr/increment-dispatch
      :v "C-a" #'evil-numbers/inc-at-pt-incremental
      :v "C-S-a" #'evil-numbers/inc-at-pt
      :n "C-x" #'fr/decrement-dispatch
      :v "C-x" #'evil-numbers/dec-at-pt-incremental
      :n "C-h" #'evil-window-left
      :n "C-j" #'evil-window-down
      :n "C-k" #'evil-window-up
      :n "C-l" #'evil-window-right
      :desc "Previous buffer" :n "<mouse-8>" #'previous-buffer
      :desc "Next buffer" :n "<mouse-9>" #'next-buffer
      :desc "Previous buffer" :n "H" #'previous-buffer
      :desc "Next buffer" :n "L" #'next-buffer
      :v "gss" #'sort-lines
      (:when (modulep! :term ghostel)
        :desc "Toggle ghostel popup" :n "C-/" #'+ghostel/toggle))

(map! :leader
      "x" nil
      "e" #'embark-act
      (:prefix "x"
               (:when (modulep! :checkers syntax -flymake)
                 :desc "Toggle flycheck" "x" #'fr/flycheck-toggle-error-list))
      :desc "Toggle scratch buffer" "S" #'doom/toggle-scratch-buffer
      (:prefix "s"
               (:when (modulep! :completion vertico)
                 :desc "Ripgrep" "g" #'consult-ripgrep)
               (:when (modulep! :tools pass)
                 (:prefix ("p" . "project")
                  :desc "Search project" "p" #'+default/search-project
                  :desc "Search other project" "o" #'+default/search-other-project)
                 (:prefix ("P" . "pass")
                  :desc "Username" "u" #'+pass/copy-user
                  :desc "Password" "p" #'+pass/consult)))
      (:prefix "i"
       :desc "Nerd" "n" #'nerd-icons-insert)
      (:prefix "p"
       :desc "Cleanup know projects" "K" #'projectile-cleanup-known-projects)
      (:prefix "o"
       :desc "Open URL using generic browser" "g" #'browse-url-generic
       :desc "Open URL" "w" #'browse-url
       :desc "Contacts" "c" #'org-contacts
       :desc "Calendar" "C" #'calfw-org-open-calendar
       (:prefix "a"
        :desc "GTD Agenda" "g" (lambda () (interactive) (org-agenda nil "g"))
        :desc "Daily Agenda" "d" (lambda () (interactive) (org-agenda nil "d"))
        :desc "Weekly Agenda" "w" (lambda () (interactive) (org-agenda nil "w"))
        :desc "Weekly Review" "r" (lambda () (interactive) (org-agenda nil "r"))))
      (:prefix "A"
               (:when (modulep! :tools pass)
                 :desc "Pass" "p" #'pass)
               (:when (modulep! :app rss)
                 :desc "Elfeed" "n" #'elfeed))
      (:prefix "f"
               (:when (modulep! :emacs dired)
                 :desc "Open directory in dirvish" "M" #'dirvish))
      (:prefix "h"
       :desc "Choose theme" "T" #'load-theme
       :desc "Toggle echo-area" "e" #'fr/toggle-echo-area-messages)
      (:prefix "t"
       :desc "Automatic line breaking" "a" #'auto-fill-mode)
      (:prefix "n"
               (:when (modulep! :lang org +roam)
                 (:prefix "r"
                          (:when (modulep! :lang org +mem)
                            "s" nil)))))

(after! which-key
  ;; HACK: In Doom's `map!', a labelled `:prefix' replaces the whole prefix
  ;; keymap, discarding earlier bindings. Since `config.org' loads after
  ;; modules, keep prefixes bare and add labels through which-key instead.
  (which-key-add-keymap-based-replacements doom-leader-map
    "A" (cons "app" (lookup-key doom-leader-map (kbd "A")))))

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

(when (modulep! :completion vertico)
  (when (modulep! :config default +bindings)
    ;; Adapted from doomemacs/doomemacs@20393c7.
    (defadvice! fr/man-or-woman ()
      "Use `consult-man' at point when possible, falling back to `woman'."
      :override #'+default/man-or-woman
      (interactive)
      (if (and (not (featurep :system 'macos))
               (executable-find "man"))
          (if (fboundp #'consult-man)
              (consult-man (Man-default-man-entry))
            (call-interactively (or (command-remapping #'man) #'man)))
        (call-interactively #'woman)))))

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
        (apply fn args)))))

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

(add-to-list 'auto-mode-alist
             '("/\\.?config/git/.*\\'" . gitconfig-mode))

(after! git-commit
  (setopt git-commit-summary-max-length 72)
  (add-hook! 'git-commit-mode-hook
    (setopt-local fill-column 72)))

(when (modulep! :tools magit)
  (setopt magit-repository-directories `(("~/Projects" . 2)
                                         (,(xdg-user-dir "DOCUMENTS") . 1)
                                         ("~/.local/share/chezmoi" . 1)))
  (setopt magit-clone-default-directory "~/Projects/git/")

  (after! magit
    ;; HACK: Override magit-log defaults
    (put 'magit-log-mode 'magit-log-default-arguments
         '("--graph" "-n256" "--decorate" "--color" "--show-signature"))

    ;; New worktree branches have no upstream, so Magit shows "Recent commits"
    ;; using the `unpushed' section type; show it instead of folding it.
    (setopt magit-section-initial-visibility-alist
            '((stashes . hide)
              (unpushed . show))))

  (defvar fr/magit-dedicated--frame nil
    "Frame used by the dedicated Magit session.")

  (defun fr/magit-dedicated--frame-p (frame)
    "Return non-nil when FRAME belongs to a dedicated Magit session."
    (or (eq frame fr/magit-dedicated--frame)
        (and (frame-live-p frame)
             (frame-parameter frame 'magit-dedicated))))

  (defun fr/magit-dedicated--no-associate-a (fn frame &optional new-frame-p)
    "Skip workspace association for dedicated Magit frames."
    (unless (fr/magit-dedicated--frame-p frame)
      (funcall fn frame new-frame-p)))

  (defun fr/magit-dedicated--skip-persp-delete-a (fn frame)
    "Skip persp frame hook for dedicated Magit frames."
    (unless (fr/magit-dedicated--frame-p frame)
      (funcall fn frame)))

  (defun fr/magit-dedicated--skip-workspaces-delete-a (fn &optional frame)
    "Skip workspace deletion hook for dedicated Magit frames."
    (unless (fr/magit-dedicated--frame-p (or frame (selected-frame)))
      (funcall fn frame)))

  (advice-add #'+workspaces-associate-frame-fn :around #'fr/magit-dedicated--no-associate-a)
  (advice-add #'persp-delete-frame :around #'fr/magit-dedicated--skip-persp-delete-a)
  (advice-add #'+workspaces-delete-associated-workspace-h :around #'fr/magit-dedicated--skip-workspaces-delete-a)

  (defun fr/magit-dedicated--bury-a (fn &optional kill-buffer)
    "Close the dedicated Magit frame when quitting its status buffer."
    (if (and (fr/magit-dedicated--frame-p (selected-frame))
             (eq major-mode 'magit-status-mode))
        (progn
          (when kill-buffer (kill-buffer))
          (delete-frame))
      (funcall fn kill-buffer)))

  (advice-add #'+magit/quit :around #'fr/magit-dedicated--bury-a)
  (advice-add #'magit-mode-bury-buffer :around #'fr/magit-dedicated--bury-a)

  (defun fr/magit-dedicated (dir)
    "Open Magit for DIR in a TTY frame closed with `q'."
    (interactive "D")
    (setq fr/magit-dedicated--frame (selected-frame))
    (magit-status dir)))

(when (modulep! :tools magit)
  (after! magit
    (defun fr/magit--worktree-for-current-revision ()
      "Return the worktree directory matching the current revision buffer.
Return nil when no worktree has the revision's branch or commit checked out."
      (when (derived-mode-p 'magit-revision-mode)
        (let ((rev (bound-and-true-p magit-buffer-revision))
              (oid (bound-and-true-p magit-buffer-revision-oid)))
          (when (stringp rev)
            (let ((branch-rev (if (string-prefix-p "refs/heads/" rev)
                                  (substring rev (length "refs/heads/"))
                                rev)))
              (or (cl-loop
                   for wt in (magit-list-worktrees)
                   for branch = (nth 2 wt)
                   when (and branch (equal branch branch-rev))
                   return (nth 0 wt))
                  (and (stringp oid)
                       (cl-loop
                        for wt in (magit-list-worktrees)
                        for commit = (nth 1 wt)
                        when (and commit
                                  (equal (downcase commit) (downcase oid)))
                        return (nth 0 wt)))))))))

    (defadvice! fr/magit--visit-worktree-file-in-own-worktree-a
        (fn force-worktree &optional display)
      "Call FN with FORCE-WORKTREE and DISPLAY in the matching worktree."
      :around #'magit-diff-visit-file--internal
      (let ((worktree (and force-worktree
                           (fr/magit--worktree-for-current-revision))))
        (if worktree
            (let ((default-directory worktree))
              (funcall fn force-worktree display))
          (funcall fn force-worktree display))))))

(when (modulep! :tools magit)
  (after! magit
    (defun fr/magit-refs-status-at-point ()
      "Open Magit status for the branch or worktree at point."
      (interactive)
      (let* ((branch (magit-section-value-if 'branch))
             (branch (and (stringp branch)
                          (if (string-prefix-p "refs/heads/" branch)
                              (substring branch (length "refs/heads/"))
                            branch)))
             (worktree (and branch
                            (cl-loop
                             for wt in (magit-list-worktrees)
                             for wt-branch = (nth 2 wt)
                             when (equal wt-branch branch)
                             return (nth 0 wt)))))
        (cond
         ((not branch)
          (call-interactively #'magit-show-commit))
         (worktree
          (if (file-equal-p worktree (magit-toplevel))
              (magit-status worktree)
            (magit-worktree-status worktree)))
         ((magit-local-branch-p branch)
          (when (y-or-n-p (format "Branch %s has no worktree; create one? "
                                  branch))
            (magit-worktree-checkout
             (magit--read-worktree-directory branch)
             branch)))
         (t
          (magit-show-commit branch)))))

    (define-key magit-status-mode-map (kbd "w") #'magit-worktree-status)
    (define-key magit-status-mode-map (kbd "W") #'magit-worktree)
    (define-key magit-refs-mode-map (kbd "S-<return>")
                #'fr/magit-refs-status-at-point)
    (define-key magit-refs-mode-map (kbd "S-RET")
                #'fr/magit-refs-status-at-point)))

(when (modulep! :tools magit)
  (after! magit
    (defgroup fr/git-commit nil
      "Conventional Commit completion in Git commit buffers."
      :group 'magit)

    (defcustom fr/git-commit-types
      '("feat" "fix" "docs" "style" "refactor" "perf" "test"
        "build" "ci" "cd" "chore" "revert")
      "Commit types offered when `prek.toml' declares none."
      :type '(repeat string)
      :group 'fr/git-commit)

    (defcustom fr/git-commit-type-descriptions
      '(("feat" . "new feature")
        ("fix" . "bug fix")
        ("docs" . "documentation")
        ("style" . "formatting")
        ("refactor" . "restructure")
        ("perf" . "performance")
        ("test" . "tests")
        ("build" . "build system")
        ("ci" . "continuous integration")
        ("cd" . "continuous delivery")
        ("chore" . "maintenance")
        ("revert" . "revert"))
      "Short descriptions shown next to commit types."
      :type '(alist :key-type string :value-type string)
      :group 'fr/git-commit)

    (defcustom fr/git-commit-multi-scope nil
      "Whether scope completion continues after a comma.
When nil, only the first scope in a header is completed."
      :type 'boolean
      :group 'fr/git-commit)

    (defcustom fr/git-commit-history-limit 1000
      "Maximum number of commits read from history for scopes."
      :type 'natnum
      :group 'fr/git-commit)

    (defvar-local fr/git-commit--toplevel nil
      "Cached repository root of the current commit buffer.")

    (defvar-local fr/git-commit--prek 'unspecified
      "Cached (TYPES . SCOPES) from prek.toml, or `unspecified'.")

    (defvar-local fr/git-commit--scopes nil
      "Cached Conventional Commit scopes for the current commit buffer.")

    (defun fr/git-commit--reset-cache ()
      "Drop cached completion data for a new commit message."
      (setq fr/git-commit--toplevel nil
            fr/git-commit--prek 'unspecified
            fr/git-commit--scopes nil))

    (add-hook 'git-commit-setup-hook #'fr/git-commit--reset-cache)

    (defun fr/git-commit--get-toplevel ()
      "Return and cache the repository root."
      (or fr/git-commit--toplevel
          (setq fr/git-commit--toplevel (magit-toplevel))))

    (defun fr/git-commit--read-prek ()
      "Return (TYPES . SCOPES) declared in prek.toml.
Return nil when the file or its conventional hook is absent."
      (when-let* ((toplevel (fr/git-commit--get-toplevel))
                  (file (expand-file-name "prek.toml" toplevel))
                  ((file-readable-p file)))
        (with-temp-buffer
          (insert-file-contents file)
          (goto-char (point-min))
          (when (re-search-forward "^args = \\[\\(.*--scopes=.*\\)\\]$" nil t)
            (let ((line-end (match-end 0))
                  types scopes)
              (goto-char (match-beginning 1))
              (while (re-search-forward "\"\\([^\"]+\\)\"" line-end t)
                (let ((element (match-string 1)))
                  (cond ((string-prefix-p "--scopes=" element)
                         (setq scopes
                               (split-string
                                (substring element (length "--scopes="))
                                "," t)))
                        ((not (string-prefix-p "-" element))
                         (push element types)))))
              (cons (nreverse types) scopes))))))

    (defun fr/git-commit--get-prek ()
      "Return cached prek.toml data, reading it on first use."
      (if (not (eq fr/git-commit--prek 'unspecified))
          fr/git-commit--prek
        (setq fr/git-commit--prek (fr/git-commit--read-prek))))

    (defun fr/git-commit--types ()
      "Return commit types from prek.toml or `fr/git-commit-types'."
      (or (car (fr/git-commit--get-prek))
          fr/git-commit-types))

    (defun fr/git-commit--history-scopes ()
      "Return scopes used in the repository history."
      (when-let* ((toplevel (fr/git-commit--get-toplevel)))
        (let ((default-directory toplevel)
              scopes)
          (dolist (subject (magit-git-lines
                            "log" "--pretty=format:%s"
                            (format "-n%d" fr/git-commit-history-limit)))
            (unless (string-match-p "\\`\\(?:fixup\\|squash\\)! " subject)
              (when (string-match "\\`[[:alpha:]]+(\\([^)]*\\))" subject)
                (dolist (scope (split-string (match-string 1 subject)
                                             "," t "[ \t]+"))
                  (push (string-trim scope) scopes)))))
          (nreverse scopes))))

    (defun fr/git-commit--get-scopes ()
      "Return cached scopes, preferring prek.toml over history."
      (or fr/git-commit--scopes
          (setq fr/git-commit--scopes
                (or (cdr (fr/git-commit--get-prek))
                    (delete-dups (fr/git-commit--history-scopes))))))

    (defun fr/git-commit--annotate-type (type)
      "Return a short description of TYPE for completion."
      (when-let* ((description
                   (cdr (assoc type fr/git-commit-type-descriptions))))
        (concat " " (propertize description 'face 'completions-annotations))))

    (defun fr/git-commit-capf ()
      "Complete Conventional Commit types and scopes at point."
      (when (and (bound-and-true-p git-commit-mode)
                 (<= (point)
                     (save-excursion
                       (goto-char (point-min))
                       (line-end-position))))
        (let ((beg (line-beginning-position))
              (end (point))
              (case-fold-search nil))
          (save-excursion
            (goto-char beg)
            (cond
             ;; Type, before the scope parenthesis.
             ((and (looking-at "[a-z]*")
                   (= (match-end 0) end)
                   (or (> end beg)
                       (not (looking-at-p "[[:alpha:]]")))
                   (not (save-excursion (search-forward "(" end t))))
              (list beg end (fr/git-commit--types)
                    :annotation-function #'fr/git-commit--annotate-type))
             ;; Scope, inside the header parenthesis.
             ((and (search-forward "(" end t)
                   (string-match-p
                    "\\`[[:alpha:]]+\\'"
                    (buffer-substring-no-properties beg (1- (point))))
                   (not (save-excursion (search-forward ")" end t))))
              (let* ((open (1- (point)))
                     (comma (save-excursion
                              (goto-char end)
                              (search-backward "," open t))))
                (when (or fr/git-commit-multi-scope (not comma))
                  (let ((start (if comma (1+ comma) (1+ open))))
                    (save-excursion
                      (goto-char start)
                      (skip-chars-forward " \t" end)
                      (setq start (point)))
                    (list start end (fr/git-commit--get-scopes)))))))))))

    (defun fr/git-commit-setup ()
      "Add Conventional Commit completion to the current buffer."
      (add-hook 'completion-at-point-functions #'fr/git-commit-capf 0 t))

    (defun fr/git-commit--finalize ()
      "Drop dabbrev and enable auto completion after commit setup."
      (remove-hook 'completion-at-point-functions #'dabbrev-capf t)
      (remove-hook 'completion-at-point-functions #'cape-dabbrev t)
      (setq-local corfu-auto t)
      ;; `corfu-auto' is read when `corfu-mode' starts, so restart it.
      (when (bound-and-true-p corfu-mode)
        (corfu-mode -1)
        (corfu-mode +1)))

    (add-hook 'git-commit-setup-hook #'fr/git-commit-setup)
    (add-hook! 'git-commit-setup-hook :append #'fr/git-commit--finalize)))

(when (modulep! :tools magit)
  (after! magit
    (defface fr/magit-backtick-code
      '((t :inherit font-lock-constant-face))
      "Face for inline code in commit messages."
      :group 'magit-faces)

    (defun fr/magit--wash-backticks ()
      "Render `code` and `code' spans in the current buffer."
      (save-excursion
        (goto-char (point-min))
        (while (re-search-forward "`\\([^`'\n]+\\)['`]" nil t)
          (let ((beg (match-beginning 0))
                (end (match-end 0))
                (code-beg (match-beginning 1))
                (code-end (match-end 1)))
            ;; Leave runs of multiple backticks, such as code fences, alone.
            (unless (or (eq (char-before beg) ?`)
                        (eq (char-after end) ?`))
              (put-text-property code-beg code-end
                                 'font-lock-face 'fr/magit-backtick-code)
              (put-text-property beg code-beg
                                 'invisible 'fr/magit-backtick)
              (put-text-property code-end end
                                 'invisible 'fr/magit-backtick))))))

    (defun fr/magit--enable-backtick-invisibility ()
      "Enable hidden commit-message backticks in the current buffer."
      (add-to-invisibility-spec 'fr/magit-backtick))

    (add-hook! 'magit-mode-hook #'fr/magit--enable-backtick-invisibility)
    (add-hook! 'magit-log-wash-summary-hook :append #'fr/magit--wash-backticks)
    (add-hook! 'magit-revision-wash-message-hook :append #'fr/magit--wash-backticks)))

(when (modulep! :tools magit)
  (after! magit
    (defun fr/magit--file-sections (section)
      "Return all file sections below SECTION."
      (let ((sections (when (eq (oref section type) 'file)
                        (list section))))
        (dolist (child (oref section children))
          (setq sections (nconc sections (fr/magit--file-sections child))))
        sections))

    (defun fr/magit--generated-files (files)
      "Return FILES marked linguist-generated in the current repository."
      (when-let* ((toplevel (magit-toplevel))
                  (files (delete-dups files)))
        (let ((default-directory toplevel)
              generated)
          (with-temp-buffer
            ;; -z: path NUL attribute NUL value NUL, robust for odd file names.
            (apply #'magit-git-insert
                   "check-attr" "-z" "linguist-generated" "--" files)
            (let ((fields (split-string (buffer-string) "\0" t)))
              (while fields
                (let ((file (pop fields)))
                  (pop fields) ; attribute name
                  (when (equal (pop fields) "true")
                    (push file generated))))))
          generated)))

    (defun fr/magit--generated-face ()
      "Return the face for generated file markers.
Use the current Doom theme palette, falling back to plain orange."
      (list :inherit 'magit-diff-file-heading
            :foreground (or (doom-color 'orange) "orange")))

    (defun fr/magit--annotate-generated (section)
      "Mark SECTION as generated and hide its body."
      (when-let* ((content (oref section content)))
        (save-excursion
          (goto-char (1- content))
          (unless (search-backward "[generated]" (line-beginning-position) t)
            (let ((inhibit-read-only t)
                  (beg (point)))
              (insert " [generated]")
              ;; An overlay outranks the heading highlight overlay and
              ;; survives font-lock, which drops the text face property.
              (let ((overlay (make-overlay beg (point))))
                (overlay-put overlay 'face (fr/magit--generated-face))
                (overlay-put overlay 'priority 10)
                (overlay-put overlay 'evaporate t))))))
      (magit-section-hide section))

    (defun fr/magit-hide-generated-diffs ()
      "Hide and annotate diff sections of linguist-generated files."
      (when-let* ((sections (fr/magit--file-sections magit-root-section))
                  (files (delq nil (mapcar (lambda (section) (oref section value))
                                           sections)))
                  (generated (fr/magit--generated-files files)))
        (dolist (section sections)
          (when (member (oref section value) generated)
            (fr/magit--annotate-generated section)))))

    (add-hook! 'magit-refresh-buffer-hook #'fr/magit-hide-generated-diffs)))

(use-package! magit-delta
  :when (and (modulep! :tools magit +delta)
             (executable-find "delta"))
  :hook (magit-mode . magit-delta-mode)
  :config
  (setopt magit-delta-default-dark-theme "gruvbox-dark")
  (setopt magit-delta-default-light-theme "gruvbox-light")
  (setopt magit-delta-hide-plus-minus-markers nil))

(use-package! magit-todos
  :when (and (modulep! :tools magit)
             (modulep! :ui hl-todo))
  :after magit
  :custom
  (magit-todos-ignored-keywords '("NOTE" "INFO" "MAYBE" "HACK" "TEMP"
                                  "KLUDGE" "DONT" "OKAY" "PROG" "THEM"
                                  "NEXT" "DONE"))
  (magit-todos-exclude-globs '(".git/"
                              "home/dot_config/doom/modules/*/*/README.org"))
  :config
  (magit-todos-mode 1)

  (defun fr/magit-todos--disable-in-org-dir-h ()
    "Disable magit-todos in Magit buffers for the org directory repository."
    (let ((toplevel (magit-toplevel)))
      (when (and toplevel
                 (bound-and-true-p org-directory)
                 (file-in-directory-p toplevel org-directory))
        (setq-local magit-status-sections-hook
                    (remove #'magit-todos--insert-todos
                            magit-status-sections-hook)))))

  (add-hook! 'magit-mode-hook #'fr/magit-todos--disable-in-org-dir-h))

(setopt projectile-project-search-path '(("~/Projects/" . 2)))

(defvar fr/pdf-tools--building nil
  "Non-nil while an epdfinfo build is in progress.")

(defun fr/pdf-tools-stamp (&optional source-directory)
  "Return the expected build stamp for PDF Tools' epdfinfo server.
SOURCE-DIRECTORY defaults to the straight package repository."
  (let ((source (or source-directory
                    (fr/native-module-source-directory "pdf-tools"))))
    (format "poppler=%s\npoppler-glib=%s\nemacs=%s\nsource=%s\n"
            (fr/native-module-pkg-version "poppler")
            (fr/native-module-pkg-version "poppler-glib")
            emacs-version
            (fr/native-module-source-fingerprint source '("server")))))

(defun fr/pdf-tools--stage-source (source directory)
  "Copy PDF Tools server sources from SOURCE into DIRECTORY."
  (let ((server (expand-file-name "server" directory)))
    (make-directory directory t)
    (when (file-exists-p server)
      (delete-directory server t))
    (copy-directory (expand-file-name "server" source)
                    server nil t t)))

(defun fr/pdf-tools-ready-p ()
  "Return non-nil if epdfinfo is current and usable."
  (and (file-executable-p pdf-info-epdfinfo-program)
       (fr/native-module-stamp-matches-p
        (fr/native-module-directory "pdf-tools")
        (fr/pdf-tools-stamp))
       (or (pdf-info-running-p)
           (ignore-errors (pdf-info-check-epdfinfo) t))))

(defun fr/pdf-tools--build-finished (executable stamp)
  "Handle finished epdfinfo build with EXECUTABLE and expected STAMP."
  (setq fr/pdf-tools--building nil)
  (if (not executable)
      (message "PDF Tools: epdfinfo build failed; see compilation buffer")
    (condition-case err
        (progn
          (when (pdf-info-running-p)
            (pdf-info-quit))
          (setopt pdf-info-epdfinfo-program executable)
          (fr/native-module-write-stamp
           (fr/native-module-directory "pdf-tools")
           stamp)
          (let ((pdf-info-restart-process-p t))
            (pdf-info-process-assert-running)
            (pdf-tools-install-noverify))
          (message "PDF Tools: epdfinfo built successfully"))
      (error
       (message "PDF Tools: failed to activate rebuilt epdfinfo: %s"
                (error-message-string err))))))

(defun fr/pdf-tools-ensure-server ()
  "Start an asynchronous epdfinfo build if one is not already running.
Return non-nil if a build is running or the server is ready."
  (cond
   (fr/pdf-tools--building t)
   ((fr/pdf-tools-ready-p) t)
   (t
    (condition-case err
        (let* ((directory (fr/native-module-directory "pdf-tools"))
               (source (fr/native-module-source-directory "pdf-tools"))
               (build-directory (expand-file-name "server" directory)))
          (fr/pdf-tools--stage-source source directory)
          (let ((stamp (fr/pdf-tools-stamp directory)))
            (setq fr/pdf-tools--building t)
            (save-window-excursion
              (pdf-tools-build-server
               directory t nil
               (lambda (executable)
                 (fr/pdf-tools--build-finished executable stamp))
               build-directory)))
          t)
      (error
       (setq fr/pdf-tools--building nil)
       (message "PDF Tools: failed to start epdfinfo build: %s"
                (error-message-string err))
       nil)))))

(defun fr/pdf-tools--pdf-view-mode-a (fn &rest args)
  "Enable `pdf-view-mode' only when epdfinfo is ready.
Otherwise start an asynchronous build and leave the buffer in
`fundamental-mode' until the build finishes."
  (if (fr/pdf-tools-ready-p)
      (apply fn args)
    (fundamental-mode)
    (when (fr/pdf-tools-ensure-server)
      (message "PDF Tools: building epdfinfo server; the PDF will reopen when ready"))))

(when (modulep! :tools pdf)
  (after! pdf-view
    (setopt pdf-info-epdfinfo-program
            (expand-file-name "epdfinfo"
                              (fr/native-module-directory "pdf-tools")))
    (advice-add 'pdf-view-mode :around
                #'fr/pdf-tools--pdf-view-mode-a))

  (after! pdf-tools
    (advice-remove 'pdf-view-mode #'+pdf--install-epdfinfo-a))

  ;; FIX: pdf-view-roll-minor-mode has been broken in Emacs 31
  ;; (add-hook 'pdf-view-mode-hook #'pdf-view-roll-minor-mode)
  (add-hook 'pdf-view-mode-hook #'(lambda () (hl-line-mode 0)))

  (map! :map pdf-view-mode-map
        :n "K" #'pdf-roll-previous-page
        :n "J" #'pdf-roll-next-page
        :n "S-<wheel-up>" #'pdf-roll-previous-page
        :n "S-<wheel-down>" #'pdf-roll-next-page
        :n "gp" #'pdf-view-goto-page))

(defvar fr/emureader--pending-stamp nil
  "Build stamp for the emureader module build in progress.")

(defun fr/emureader-stamp (&optional source-directory)
  "Return the expected build stamp for emureader.
SOURCE-DIRECTORY defaults to the straight package repository."
  (let ((source (or source-directory
                    (fr/native-module-source-directory "emureader"))))
    (format "mupdf=%s\nemacs=%s\nsource=%s\n"
            (fr/native-module-pkg-version "mupdf")
            emacs-version
            (fr/native-module-source-fingerprint
             source '("Makefile" "render")))))

(defun fr/emureader--stage-source (source directory)
  "Copy emureader build inputs from SOURCE into DIRECTORY."
  (make-directory directory t)
  (copy-file (expand-file-name "Makefile" source)
             (expand-file-name "Makefile" directory) t)
  (let ((render (expand-file-name "render" directory)))
    (when (file-exists-p render)
      (delete-directory render t))
    (copy-directory (expand-file-name "render" source)
                    render nil t t)))

(defun fr/emureader--building-p ()
  "Return non-nil if an emureader module compilation is running."
  (when-let* ((process (get-buffer-process
                        "*emureader-module-compilation*")))
    (process-live-p process)))

(defun fr/emureader-build-a (fn &rest args)
  "Stage emureader sources, then build the module using FN and ARGS."
  (let* ((directory (fr/native-module-directory "emureader"))
         (source (fr/native-module-source-directory "emureader")))
    (setq fr/emureader--pending-stamp nil)
    (condition-case err
        (progn
          (fr/emureader--stage-source source directory)
          ;; Upstream `emureader-build' deletes the module unconditionally.
          (unless (file-exists-p emureader-module)
            (write-region "" nil emureader-module nil 'silent))
          (setq fr/emureader--pending-stamp (fr/emureader-stamp directory))
          (save-window-excursion
            (apply fn args)))
      (error
       (setq fr/emureader--pending-stamp nil)
       (signal (car err) (cdr err))))))

(defun fr/emureader--post-build-a (fn compilation-buffer status)
  "Run FN, recording the build stamp on build completion."
  (let ((stamp fr/emureader--pending-stamp)
        (directory (fr/native-module-directory "emureader")))
    (setq fr/emureader--pending-stamp nil)
    (if (not (string-prefix-p "finished" status))
        (funcall fn compilation-buffer status)
      (when stamp
        (fr/native-module-write-stamp directory stamp))
      (if (and stamp (featurep 'emureader-dyn))
          ;; The module already loaded in this Emacs process cannot be
          ;; replaced safely, so leave the running session untouched.
          (message "Emureader: module rebuilt; restart Emacs to load it")
        (condition-case err
            (funcall fn compilation-buffer status)
          (error
           (when stamp
             (let ((stamp-file (fr/native-module-stamp-file directory)))
               (when (file-exists-p stamp-file)
                 (delete-file stamp-file))))
           (signal (car err) (cdr err))))))))

(defun fr/emureader-module-stale-p ()
  "Return non-nil if emureader's module is missing or stale."
  (not (and (file-exists-p emureader-module)
            (fr/native-module-stamp-matches-p
             (fr/native-module-directory "emureader")
             (fr/emureader-stamp)))))

(defun fr/emureader-module-available-p ()
  "Return non-nil if emureader's native module is loaded.
Load a current module from disk if it has not been loaded yet."
  (or (featurep 'emureader-dyn)
      (when (not (fr/emureader-module-stale-p))
        (condition-case nil
            (progn
              (emureader--load-module)
              (featurep 'emureader-dyn))
          (error nil)))))

(defun fr/emureader-ensure-module ()
  "Ensure emureader's native module is current.
Start an asynchronous rebuild if the module is missing or stale."
  (unless (and (fr/emureader-module-available-p)
               (not (fr/emureader-module-stale-p)))
    (unless (fr/emureader--building-p)
      (condition-case err
          (emureader-build)
        (error
         (message "emureader: failed to start module build: %s"
                  (error-message-string err)))))))

(when (modulep! :tools emureader)
  (after! emureader
    (setq emureader-directory (fr/native-module-directory "emureader")
          emureader-module (expand-file-name
                            (concat "emureader-dyn" module-file-suffix)
                            emureader-directory))
    (advice-add 'emureader-build :around #'fr/emureader-build-a)
    (advice-add 'emureader--post-build :around
                #'fr/emureader--post-build-a)
    (advice-add 'emureader-module-available-p :override
                #'fr/emureader-module-available-p)
    (advice-add 'emureader-ensure-module :override
                #'fr/emureader-ensure-module)))

(when (modulep! :tools pdf)
  (use-package! pdf-misc
    :after pdf-view
    :bind (:map pdf-view-mode-map
                ([remap pdf-misc-print-document] . 'fr/pdf-misc-print-pages))
    :config
    (setopt pdf-misc-print-program-executable (executable-find "lp"))

    (defun fr/pdf-misc-print-pages (filename pages &optional interactive-p)
      "Wrapper for `pdf-misc-print-document' to add page selection support"
      (interactive (list (pdf-view-buffer-file-name)
                         (read-string "Page range (empty for all pages): "
                                      (number-to-string (pdf-view-current-page)))
                         t)
                   pdf-view-mode)
      (let ((pdf-misc-print-program-args
             (if (not (string-blank-p pages))
                 (cons (concat "-P " pages) pdf-misc-print-program-args)
               pdf-misc-print-program-args)))
        (pdf-misc-print-document filename)))))

(setq calc-algebraic-mode t)

(setopt treesit-auto-install-grammar 'always)

(after! elisp-mode
  (map! :map emacs-lisp-mode-map
        :localleader
        (:prefix "e"
         :desc "Evaluate buffer" "b" #'eval-buffer
         :desc "Evaluate region" "r" #'eval-region
         :desc "Load library" "l" #'load-library
         (:when (modulep! :tools eval)
           :desc "Evaluate last" "e" #'eros-eval-last-sexp
           :desc "Inspect last" "i" #'eros-inspect-last-result
           :desc "Evaluate defun" "d" #'eros-eval-defun))))

(when (modulep! :lang common-lisp)
  (add-to-list '+lisp-quicklisp-paths (expand-file-name "quicklisp" (xdg-data-home)))

  (after! sly
    (map! :map lisp-mode-map
          :localleader
          (:prefix "e"
                   (:when (modulep! :tools eval)
                     :desc "Evaluate last" "e" #'eros-eval-last-sexp
                     :desc "Inspect last" "i" #'eros-inspect-last-result
                     :desc "Evaluate defun (async)" "f" #'eros-eval-defun)))))

(when (modulep! :lang org)
  (setopt org-directory (expand-file-name "org" (xdg-user-dir "DOCUMENTS")))

  (setopt org-log-into-drawer t)
  (setopt org-log-done 'time)

  (setopt org-hide-emphasis-markers t)
  (setopt org-edit-src-persistent-message nil)

  (setopt org-startup-with-link-previews t)

  (setopt org-read-date-force-compatible-dates nil)

  (setopt org-table-shrunk-column-indicator "...")

  ;; BUG: The second format is displayed incorrectly.
  ;; For example:
  ;; SCHEDULED: <2025-09-26 Fri 02:00 PM-16:00>
  ;; The end time is shown in 24-hour format instead of using %I:%M %p.
  ;; (setopt org-display-custom-times t)
  ;; (setopt org-timestamp-custom-formats '("%Y-%m-%d %a" . "%Y-%m-%d %a %I:%M %p"))

  ;; Doom opens agenda buffers with `org-inhibit-startup' and restarts them
  ;; with `org-inhibit-startup-visibility-stuff' when agenda already moved
  ;; point, so startup folding does not hide the visited entry. That also
  ;; leaves PROPERTIES/LOGBOOK drawers unfolded, so reapply startup visibility.
  ;; Doom sets `org-startup-folded' to nil: this only hides drawers and blocks,
  ;; while respecting per-file startup settings and VISIBILITY properties.
  (defun fr/org-apply-startup-visibility ()
    "Apply Org startup visibility after mode initialization and agenda restarts."
    (when (eq major-mode 'org-mode)
      (org-cycle-set-startup-visibility)))

  (add-hook! org-mode #'fr/org-apply-startup-visibility)

  ;; QoL
  (defun fr/org-done-at-time (time)
    "Mark the current Org entry DONE at TIME."
    (interactive
     (list
      (let ((org-read-date-prefer-future nil))
        (org-read-date t t nil "Done at: " (org-current-effective-time)))))
    (let ((orig-auto-repeat (symbol-function #'org-auto-repeat-maybe))
          (orig-float-time (symbol-function #'float-time)))
      (cl-letf (((symbol-function #'org-current-effective-time)
                 (lambda (&rest _) time))
                ;; Auto-repeat reads `org-today' and `float-time' directly
                ;; rather than `org-current-effective-time'.
                ((symbol-function #'org-auto-repeat-maybe)
                 (lambda (done-word)
                   (cl-letf (((symbol-function #'org-today)
                              (lambda (&rest _) (time-to-days time)))
                             ((symbol-function #'float-time)
                              (lambda (&optional arg)
                                (funcall orig-float-time (or arg time)))))
                     (funcall orig-auto-repeat done-word)))))
        (if (derived-mode-p 'org-agenda-mode)
            (org-agenda-todo 'done)
          (org-todo 'done)))))

  (defun fr/org-emphasize-dwim (char)
    "Toggle org emphasis CHAR on word or selected region.
If a region is active, emphasize it, else emphasize the word at point."
    (interactive "cEmphasis char: ")
    (if (use-region-p)
        (org-emphasize char)
      (save-excursion
        (let ((bounds (bounds-of-thing-at-point 'symbol)))
          (when bounds
            (goto-char (car bounds))
            (set-mark (cdr bounds))
            (org-emphasize char)
            (deactivate-mark))))))

  (defun fr/org-emphasize-key (char)
    "Return an interactive command that emphasizes at point with CHAR.
CHAR is passed to `fr/org-emphasize-dwim' (e.g. ?* for bold, ?/ for italic)."
    (lambda () (interactive) (fr/org-emphasize-dwim char)))

  ;; QoL
  (defun fr/org-insert-link-dwim (&optional arg)
    "If region is active use it, otherwise mark the symbol at point (if any), then call `org-insert-link'."
    (interactive "P")
    (cond
     ((use-region-p)
      (org-insert-link))
     ((let ((bounds (bounds-of-thing-at-point 'symbol)))
        (when bounds
          (goto-char (car bounds))
          (set-mark (cdr bounds))
          (if arg
              (call-interactively #'org-insert-link)
            (org-insert-link))
          (deactivate-mark)
          t)))
     (t
      (call-interactively #'org-insert-link))))

  (defun fr/org-yank-and-remove-link ()
    "Copy the Org link at point, then remove it, leaving the description."
    (interactive)
    (+org/yank-link)
    (+org/remove-link))

  (defvar fr/org-src-window-setup 'current-window
    "Window setup used when editing Org source blocks.
The dynamic popup command binds this to `other-window'.")

  ;; `org-edit-special' delegates source blocks to `org-edit-src-code', so this
  ;; advice also covers source editing started from snippets.
  (after! org-src
    (defadvice! fr/org-edit-src-code-window-setup-a (fn &rest args)
      :around #'org-edit-src-code
      (let* ((window-setup fr/org-src-window-setup)
             (org-src-window-setup window-setup)
             (display-buffer-overriding-action
              (if (eq window-setup 'current-window)
                  '((display-buffer-same-window))
                display-buffer-overriding-action)))
        (prog1
            (apply fn args)
          ;; `org-edit-src-exit' reads the buffer-local value when restoring
          ;; the window layout.
          (when (bound-and-true-p org-src-mode)
            (setq-local org-src-window-setup window-setup))))))

  (defun fr/org-edit-special-dynamic (&optional arg)
    "Edit the Org element at point, using a dynamic popup for source blocks.
With prefix ARG, pass it to `org-edit-special'."
    (interactive "P")
    (let ((fr/org-src-window-setup 'other-window))
      (org-edit-special arg)))

  (map! :map org-mode-map
        :after org
        :localleader
        "n" #'org-add-note
        "v" #'org-insert-structure-template
        "B" #'org-babel-tangle
        "D" #'org-insert-drawer
        "E" #'org-export-dispatch
        :desc "Edit source in popup" "\"" #'fr/org-edit-special-dynamic
        (:prefix "d"
                 :desc "Done at time" "D" #'fr/org-done-at-time)
        (:prefix "l"
                 "d" #'fr/org-yank-and-remove-link
                 "l" #'fr/org-insert-link-dwim)
        (:prefix "b"
                 (:prefix "t"
                          "w" #'org-table-toggle-column-width))
        (:prefix ("e" . "emphasize")
         :desc "Bold"          "b" (fr/org-emphasize-key ?*)
         :desc "Italic"        "i" (fr/org-emphasize-key ?\/)
         :desc "Underline"     "u" (fr/org-emphasize-key ?_)
         :desc "Strike-through" "s" (fr/org-emphasize-key ?\+)
         :desc "Verbatim"      "v" (fr/org-emphasize-key ?=)
         :desc "Code"          "c" (fr/org-emphasize-key ?~)))

  (map! :map telega-chat-mode-map
        :when (modulep! :app telega)
        :localleader
        (:prefix ("l" . "links")
                 "c" #'org-cliplink
                 "l" #'fr/org-insert-link-dwim)
        (:prefix ("e" . "emphasize")
         :desc "Bold"          "b" (fr/org-emphasize-key ?*)
         :desc "Italic"        "i" (fr/org-emphasize-key ?\/)
         :desc "Underline"     "u" (fr/org-emphasize-key ?_)
         :desc "Strike-through" "s" (fr/org-emphasize-key ?\+)
         :desc "Verbatim"      "v" (fr/org-emphasize-key ?=)
         :desc "Code"          "c" (fr/org-emphasize-key ?~)))

  (map! :map org-agenda-mode-map
        "<mouse-8>" #'org-agenda-earlier
        "<mouse-9>" #'org-agenda-later
        (:localleader
         "s" #'org-save-all-org-buffers
         "l" #'org-agenda-open-link
         (:prefix "d"
                  :desc "Done at time" "D" #'fr/org-done-at-time))))

(when (modulep! :lang org)
  (after! org
    (setq org-archive-tag "archive")
    (setq org-element-archive-tag "archive")
    (add-to-list 'org-default-properties "CREATED")

    (require 'searchengines)
    (dolist (pair '(("codeberg"   . "https://codeberg.org/%s")
                    ("sourcehut"  . "https://git.sr.ht/~%s")
                    ("gitlab"     . "https://gitlab.com/%s")))
      (add-to-list 'org-link-abbrev-alist pair t))

    (set-popup-rule! "^\\*Org Src"
      :actions '(fr/+popup-display-dynamic-side) :height .5 :width .5 :ttl 0 :quit nil :select t :modeline t)

    (with-no-warnings
      (custom-declare-face '+org-todo-next
                           '((t (:inherit (bold font-lock-variable-name-face org-todo)))) ""))

    (setopt org-todo-keywords
            '((sequence
               "NEXT(n)"                  ; Next Action
               "TODO(t)"                  ; Someday/Maybe
               "PROJ(p)"                  ; Project
               "WAIT(w)"                  ; Waiting for
               "LOOP(l)"                  ; Recurring
               "STRT(s)"                  ; Active/In Progress
               "HOLD(h)"                  ; On Hold
               "|"
               "DONE(d)"                  ; Completed
               )
              (sequence
               "[ ](T)"                   ; Action
               "[-](S)"                   ; Active/In Progress
               "[?](W)"                   ; On Hold
               "|"
               "[X](D)")                  ; Completed
              (sequence
               "|"
               "OKAY(O)"
               "YES(Y)"
               "NO(N)"))
            org-todo-keyword-faces
            '(("NEXT" . +org-todo-next)
              ("PROJ" . +org-todo-project)
              ("WAIT" . +org-todo-onhold)
              ("STRT" . +org-todo-active)
              ("HOLD" . +org-todo-onhold)
              ("[-]"  . +org-todo-active)
              ("[?]"  . +org-todo-onhold)
              ("NO"   . +org-todo-cancel)))

    (setopt org-todo-repeat-to-state "LOOP")

    (defvar +org-capture-inbox-file "inbox.org"
      "Default target for all entries.")

    (defvar +org-capture-metrics-file "metrics.org"
      "Default target for metrics entries.")

    (when (modulep! :email mu4e)
      (setq +org-capture-emails-file
            (expand-file-name "next.org"
                              (car (last org-agenda-files)))))

    (setopt org-capture-templates
            `(("t" "Task" entry
               (file+headline ,(expand-file-name +org-capture-inbox-file org-directory) "Tasks")
               "* TODO [#B] %?\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :prepend t
               :empty-lines 1)
              ("m" "Metrics")
              ("mw" "Weight" table-line
               (file+headline ,(expand-file-name +org-capture-metrics-file org-directory) "Weight")
               "| %U | %^{Weight} kg | %^{Note} |"
               :prepend t
               :kill-buffer t)))

    (setopt org-refile-targets '((org-agenda-files :maxlevel . 6)))

    (defun fr/org--dwim-at-toc-heading-p (context)
      "Return non-nil if CONTEXT is a toc-org heading."
      (and (fboundp 'toc-org-insert-toc)
           (bound-and-true-p toc-org-toc-org-regexp)
           (save-excursion
             (goto-char (org-element-property :begin context))
             (string-match-p toc-org-toc-org-regexp
                             (buffer-substring-no-properties
                              (line-beginning-position)
                              (line-end-position))))))

    ;; Adapted from doomemacs/modules@68a8e81.
    ;; TODO: Send this upstream to Doom: `+org/dwim-at-point' should use
    ;; `toc-org-toc-org-regexp' and `org-archive-tag' instead of hardcoded
    ;; "TOC"/"ARCHIVE" tags.
    (defadvice! fr/org-dwim-at-point (&optional arg)
      "Do-what-I-mean at point.

If on a:
- checkbox list item or todo heading: toggle it.
- citation: follow it
- headline: cycle ARCHIVE subtrees, toggle latex fragments and inline images in
  subtree; update statistics cookies/checkboxes and ToCs.
- clock: update its time.
- footnote reference: jump to the footnote's definition
- footnote definition: jump to the first reference of this footnote
- timestamp: open an agenda view for the time-stamp date/range at point.
- table-row or a TBLFM: recalculate the table's formulas
- table-cell: clear it and go into insert mode. If this is a formula cell,
  recaluclate it instead.
- babel-call: execute the source block
- statistics-cookie: update it.
- src block: execute it
- latex fragment: toggle it.
- link: follow it
- embedded Org-srs entry: update its review entry.
- otherwise, refresh all inline images in current tree."
      :override #'+org/dwim-at-point
      (interactive "P")
      (if (button-at (point))
          (call-interactively #'push-button)
        (let* ((context (org-element-context))
               (type (org-element-type context)))
          ;; skip over unimportant contexts
          (while (and context (memq type '(verbatim code bold italic underline strike-through subscript superscript)))
            (setq context (org-element-property :parent context)
                  type (org-element-type context)))
          (pcase type
            ((guard (and (modulep! :app srs)
                         (fboundp 'fr/org-srs-embed-entry-at-point-p)
                         (fr/org-srs-embed-entry-at-point-p)))
             (call-interactively #'org-srs-embed-dwim))

            ((or `citation `citation-reference)
             (org-cite-follow context arg))

            (`headline
             (cond ((memq (bound-and-true-p org-goto-map)
                          (current-active-maps))
                    (org-goto-ret))
                   ((fr/org--dwim-at-toc-heading-p context)
                    (toc-org-insert-toc)
                    (message "Updating table of contents"))
                   ((member org-archive-tag (org-get-tags))
                    (org-force-cycle-archived))
                   ((or (org-element-property :todo-type context)
                        (org-element-property :scheduled context))
                    (org-todo
                     (if (eq (org-element-property :todo-type context) 'done)
                         (or (car (+org-get-todo-keywords-for (org-element-property :todo-keyword context)))
                             'todo)
                       'done))))
             ;; Update any metadata or inline previews in this subtree
             (org-update-checkbox-count)
             (org-update-parent-todo-statistics)
             (when (fr/org--dwim-at-toc-heading-p context)
               (toc-org-insert-toc)
               (message "Updating table of contents"))
             (let* ((beg (if (org-before-first-heading-p)
                             (line-beginning-position)
                           (save-excursion (org-back-to-heading) (point))))
                    (end (if (org-before-first-heading-p)
                             (line-end-position)
                           (save-excursion (org-end-of-subtree) (point))))
                    (overlays (ignore-errors (overlays-in beg end)))
                    (latex-overlays
                     (cl-find-if (lambda (o) (eq (overlay-get o 'org-overlay-type) 'org-latex-overlay))
                                 overlays))
                    (image-overlays
                     (cl-find-if (lambda (o) (overlay-get o 'org-image-overlay))
                                 overlays)))
               (+org--toggle-inline-images-in-subtree beg end)
               (when (display-graphic-p)
                 (if (or image-overlays latex-overlays)
                     (org-clear-latex-preview beg end)
                   (org--latex-preview-region beg end)))))

            (`clock (org-clock-update-time-maybe))

            (`footnote-reference
             (org-footnote-goto-definition (org-element-property :label context)))

            (`footnote-definition
             (org-footnote-goto-previous-reference (org-element-property :label context)))

            ((or `planning `timestamp)
             (org-follow-timestamp-link))

            ((or `table `table-row)
             (if (org-at-TBLFM-p)
                 (org-table-calc-current-TBLFM)
               (ignore-errors
                 (save-excursion
                   (goto-char (org-element-property :contents-begin context))
                   (org-call-with-arg 'org-table-recalculate (or arg t))))))

            (`table-cell
             (org-table-blank-field)
             (org-table-recalculate arg)
             (when (and (string-empty-p (string-trim (org-table-get-field)))
                        (bound-and-true-p evil-local-mode))
               (evil-change-state 'insert)))

            (`babel-call
             (org-babel-lob-execute-maybe))

            (`statistics-cookie
             (save-excursion (org-update-statistics-cookies arg)))

            ((or `src-block `inline-src-block)
             (org-babel-execute-src-block arg))

            ((or `latex-fragment `latex-environment)
             (org-latex-preview arg))

            (`link
             (let* ((lineage (org-element-lineage context '(link) t))
                    (path (org-element-property :path lineage)))
               (if (and (not org-return-follows-link)
                        (or (null path) (image-supported-file-p path))
                        (functionp
                         (plist-get (cdr (assoc (org-element-property :type lineage)
                                                org-link-parameters))
                                    :preview)))
                   (+org--toggle-inline-images-in-subtree
                    (org-element-property :begin lineage)
                    (org-element-property :end lineage))
                 (org-open-at-point arg))))

            ((guard (org-element-property :checkbox (org-element-lineage context '(item) t)))
             (org-toggle-checkbox))

            (`paragraph
             (+org--toggle-inline-images-in-subtree))

            (_
             (if (or (org-in-regexp org-ts-regexp-both nil t)
                     (org-in-regexp org-tsr-regexp-both nil  t)
                     (org-in-regexp org-link-any-re nil t))
                 (call-interactively #'org-open-at-point)
               (+org--toggle-inline-images-in-subtree
                (org-element-property :begin context)
                (org-element-property :end context))))))))))

(when (modulep! :lang org)
  (setopt org-agenda-files (list (expand-file-name "agenda" org-directory)))
  (setopt org-agenda-timegrid-use-ampm t)
  (setopt org-agenda-restore-windows-after-quit t)
  (setopt org-agenda-dim-blocked-tasks 'invisible)
  (setopt org-tag-alist
          '((:startgrouptag)
            ("🏡 Place")
            (:grouptags)
            ("@home" . ?H)
            ("@gym" . ?G)
            ("@garage" . ?B)
            ("@street" . ?S)
            ("@shop" . ?M)
            ("@hospital" . ?L)
            (:endgrouptag)

            (:startgrouptag)
            ("💻 Device")
            (:grouptags)
            ("@computer" . ?C)
            ("@phone" . ?P)
            (:endgrouptag)

            (:startgroup)
            ("🕐 Difficulty")
            ("@easy" . ?E)
            (:endgroup)

            (:startgroup)
            ("🏷️ Type")
            ("@tech" . ?T)
            ("@art" . ?A)
            ("@sport" . ?s)
            ("@growth" . ?g)
            (:endgroup)

            (:startgroup)
            ("🏃 Activity")
            ("@research" . ?r)
            ("@management" . ?m)
            ("@drawing" . ?d)
            ("@workout" . ?w)
            ("@writing" . ?t)
            ("@programming" . ?p)
            ("@system" . ?a)
            ("@errands" . ?e)
            (:endgroup)))

  (defun fr/org-skip-subtree-if-priority (priority)
    "Skip an agenda subtree if it has a priority of PRIORITY.

PRIORITY may be one of the characters ?A, ?B, or ?C."
    (let ((subtree-end (save-excursion (org-end-of-subtree t)))
          (pri-value (* 1000 (- org-lowest-priority priority)))
          (pri-current (org-get-priority (thing-at-point 'line t))))
      (if (= pri-value pri-current)
          subtree-end
        nil)))

  (defun fr/org-skip-subtree-if-habit ()
    "Skip an agenda entry if it has a STYLE property equal to \"habit\"."
    (let ((subtree-end (save-excursion (org-end-of-subtree t))))
      (if (string= (org-entry-get nil "STYLE") "habit")
          subtree-end
        nil)))

  (setopt org-agenda-custom-commands
          '(("g" "GTD Agenda"
             ((agenda ""
                      ((org-agenda-span 3)
                       (org-agenda-start-day "+0d")
                       (org-deadline-warning-days 7)))
              (tags-todo "+@easy"
                         ((org-agenda-overriding-header "Easy Tasks")
                          (org-agenda-skip-function '(or (fr/org-skip-subtree-if-habit)
                                                         (org-agenda-skip-entry-if 'todo '("PROJ" "WAIT" "DONE"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Someday/Maybe Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Someday/Maybe Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Someday/Maybe Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo ".*"
                         ((org-agenda-files (list (expand-file-name "inbox.org" org-directory)))
                          (org-agenda-overriding-header "Unprocessed Inbox Tasks")))
              (tags-todo "-{.*}"
                         ((org-agenda-overriding-header "Untagged Tasks")))))
            ("d" "Daily Agenda"
             ((agenda ""
                      ((org-agenda-span 3)
                       (org-agenda-start-day "+0d")
                       (org-deadline-warning-days 1)))
              (tags-todo "+@easy"
                         ((org-agenda-overriding-header "Easy Tasks")
                          (org-agenda-skip-function '(or (fr/org-skip-subtree-if-habit)
                                                         (org-agenda-skip-entry-if 'todo '("PROJ" "WAIT" "DONE"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Next Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("TODO" "PROJ" "WAIT" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"A\"-@easy"
                         ((org-agenda-overriding-header "High Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"B\"-@easy"
                         ((org-agenda-overriding-header "Medium Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))
              (tags-todo "+PRIORITY=\"C\"-@easy"
                         ((org-agenda-overriding-header "Low Priority Waiting For Tasks")
                          (org-agenda-skip-function
                           '(or (org-agenda-skip-entry-if 'scheduled 'deadline)
                                (org-agenda-skip-entry-if 'todo '("NEXT" "TODO" "PROJ" "DONE" "LOOP"))))))))
            ("w" "Weekly Agenda"
             ((agenda ""
                      ((org-agenda-span 'week)
                       (org-agenda-start-day "+0d")
                       (org-deadline-warning-days 7)))))
            ("r" "Weekly Review"
             ((agenda ""
                      ((org-agenda-overriding-header "Completed Tasks")
                       (org-agenda-start-with-log-mode t)
                       (org-agenda-skip-function '(org-agenda-skip-entry-if 'nottodo 'done))
                       (org-agenda-span 'week)))
              (agenda ""
                      ((org-agenda-overriding-header "Unfinished Scheduled Tasks")
                       (org-agenda-start-with-log-mode t)
                       (org-agenda-skip-function '(or (fr/org-skip-subtree-if-habit)
                                                      (org-agenda-skip-entry-if 'todo 'done)))
                       (org-agenda-span 'week)))))))

  (advice-add #'org-priority-up :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-priority-down :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-deadline :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-schedule :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-store-log-note :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-todo :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-refile :after (fr/ignore-args #'org-save-all-org-buffers))
  (advice-add #'org-capture-finalize :after (fr/ignore-args #'org-agenda-redo-all))
  (advice-add #'org-agenda-redo :around #'doom-shut-up-a)

  ;; Agenda lines store markers into agenda file buffers. Killing those
  ;; buffers (e.g. `kill-current-buffer') leaves dead markers, which makes
  ;; `org-agenda-goto' fail with (wrong-type-argument number-or-marker-p nil).
  ;; Rebuild the agenda lazily when a command tries to use a dead marker.
  (defun fr/org-agenda--stale-marker-p ()
    "Return non-nil if the agenda entry at point has a dead marker."
    (let ((marker (org-get-at-bol 'org-marker)))
      (and (markerp marker)
           (null (marker-buffer marker)))))

  (defun fr/org-agenda-refresh-stale-marker-a (fn &rest args)
    "Refresh stale agenda markers before calling FN with ARGS."
    (when (and (derived-mode-p 'org-agenda-mode)
               (fr/org-agenda--stale-marker-p))
      (org-agenda-redo))
    (apply fn args))

  (dolist (cmd '(org-agenda-goto org-agenda-switch-to))
    (advice-add cmd :around #'fr/org-agenda-refresh-stale-marker-a))

  (dolist (hook '(org-after-tags-change-hook
                  org-after-refile-insert-hook
                  org-after-todo-state-change-hook
                  org-capture-after-finalize-hook))
    (add-hook hook #'org-save-all-org-buffers))

  (defun fr/org-agenda-delete-empty-blocks ()
    "Remove empty agenda blocks.
A block is identified as empty if there are fewer than
2 non-empty, visible lines in the block (excluding the line
with `org-agenda-block-separator' characters)."
    (when org-agenda-compact-blocks
      (user-error "Cannot delete empty compact blocks"))
    (setq buffer-read-only nil)
    (save-excursion
      (goto-char (point-min))
      (let* ((blank-line-re "^\\s-*$")
             (content-line-count
              ;; Initial value: the first row is counted if it is not empty and visible
              (if (and (not (looking-at-p blank-line-re))
                       (not (invisible-p (point))))
                  1
                0))
             (start-pos (point))
             (block-re (format "%c\\{10,\\}" org-agenda-block-separator)))
        (while (and (not (eobp)) (forward-line))
          (cond
           ((looking-at-p block-re)
            ;; Complete the previous block if it is empty
            (when (< content-line-count 2)
              (delete-region start-pos (1+ (point-at-bol))))
            (setq start-pos (point))
            (forward-line)
            ;; Resetting the counter for a new block, taking into account visibility
            (setq content-line-count
                  (if (and (not (looking-at-p blank-line-re))
                           (not (invisible-p (point))))
                      1
                    0)))
           ((not (looking-at-p blank-line-re))
            ;; Increment the counter only for visible non-empty lines
            (unless (invisible-p (point))
              (setq content-line-count (1+ content-line-count))))))
        ;; Processing the last block
        (when (< content-line-count 2)
          (delete-region start-pos (point-max)))
        (goto-char (point-min))
        ;; Removing a possible separator at the beginning of the buffer
        (when (looking-at-p block-re)
          (delete-region (point) (1+ (point-at-eol))))))
    (setq buffer-read-only t))

  (add-hook 'org-agenda-finalize-hook #'fr/org-agenda-delete-empty-blocks)

  (defun fr/org-agenda-redo-after-frame-delayed ()
    "Redraw *Org Agenda* with a short delay after frame creation."
    (run-with-idle-timer 0.1 nil
                         (lambda ()
                           (when (get-buffer-window "*Org Agenda*" (selected-frame))
                             (with-current-buffer "*Org Agenda*"
                               (org-agenda-redo))))))

  (add-hook 'server-after-make-frame-hook #'fr/org-agenda-redo-after-frame-delayed))

(setopt org-attach-auto-tag nil) ; Don't do it!

(when (modulep! :lang org +dragndrop)
  (after! org-download
    (setopt org-download-edit-cmd
        (concat (expand-file-name "~/.local/libexec/org-download-edit-satty") " %s"))

    (defun fr/org-download-screenshot-method (file)
      "Capture a screen region to FILE with grimblast."
      (when (file-exists-p file)
        (delete-file file))
      (call-process "grimblast" nil nil nil "save" "area" file))

    (setopt org-download-screenshot-method
            #'fr/org-download-screenshot-method)

    (defadvice! fr/org-download-edit-a ()
      "Open the image at point, resolving attachment and download links."
      :override #'org-download-edit
      (interactive)
      (let ((context (org-element-context)))
        (unless (eq (car-safe context) 'link)
          (user-error "Not on a link"))
        (let* ((type (org-element-property :type context))
               (path (url-unhex-string (org-element-property :path context)))
               (file (pcase type
                       ("attachment" (org-attach-expand path))
                       ("download"
                        (expand-file-name
                         path (or org-download-image-dir org-attach-id-dir ".")))
                       (_ path))))
          (start-process-shell-command
           "org-download-edit" "org-download-edit"
           (format org-download-edit-cmd
                   (shell-quote-wildcard-pattern file))))))))

(when (modulep! :lang org)
  (after! org
    (add-to-list 'org-modules 'ol-man))) ; Enable support for man pages

(when (modulep! :lang org)
  (after! org
    (add-to-list 'org-modules 'org-habit)

    (setq +org-habit-graph-padding 1)
    (setq +org-habit-graph-window-ratio 0.25)))

(when (modulep! :lang org)
  (after! org
    (add-to-list 'org-modules 'org-checklist)))

(when (modulep! :lang org +roam)
  (after! org-roam
    (setopt org-roam-directory (expand-file-name "roam" org-directory))
    (setopt org-roam-dailies-directory "journal")
    (add-to-list 'org-agenda-files (expand-file-name org-roam-dailies-directory org-roam-directory))

    (dolist (prop '("ROAM_ALIASES" "ROAM_REFS" "ROAM_EXCLUDE"))
      (add-to-list 'org-default-properties prop))

    (setopt org-roam-capture-templates
            '(("d" "default" plain
               "%?"
               :target (file+head "%<%Y%m%d%H%M%S>-${slug}.org"
                                  "#+title: ${title}\n")
               :unnarrowed t)))

    (setopt org-roam-dailies-capture-templates
            '(("n" "Note" entry
               "* %?\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :target (file+head "%<%Y-%m-%d>.org"
                                  "#+title: %<%Y-%m-%d>\n\n")
               :empty-lines 1)
              ("s" "Scheduled Task" entry
               "* NEXT [#B] %?\nSCHEDULED: %t\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :target (file+head "%<%Y-%m-%d>.org"
                                  "#+title: %<%Y-%m-%d>\n\n")
               :empty-lines 1)
              ("d" "Deadline Task" entry
               "* NEXT [#B] %?\nDEADLINE: %t\n:PROPERTIES:\n:CREATED: %U\n:END:"
               :target (file+head "%<%Y-%m-%d>.org"
                                  "#+title: %<%Y-%m-%d>\n\n")
               :empty-lines 1)))

    ;; INFO: Can go to dailies directly
    ;; https://github.com/org-roam/org-roam/issues/2134
    ;; https://github.com/org-roam/org-roam/pull/2141#issuecomment-3021291947 - Thanks!
    (defadvice! fr/org-roam-dailies--capture-goto-quick (fn time &optional goto keys)
      "Skip prompt for capture template with dailies goto functions."
      :around #'org-roam-dailies--capture
      (apply fn time goto
             (if goto
                 (list (car (car org-roam-dailies-capture-templates)))
               (list keys))))

    ;; INFO: QoL dwim for words
    ;; https://github.com/org-roam/org-roam/pull/2588
    (cl-defun fr/org-roam-node-insert (&optional filter-fn &key templates info)
      "Find an Org-roam node and insert (where the point is) an \"id:\" link to it.
If a region is active the link is put around the region text.
If a word is at point the link is put around that word.
Otherwise the link is inserted with the node's formatted title as description.
FILTER-FN is a function to filter out nodes: it takes an `org-roam-node',
and when nil is returned the node will be filtered out.
The TEMPLATES, if provided, override the list of capture templates (see
`org-roam-capture-'.)
The INFO, if provided, is passed to the underlying `org-roam-capture-'."
      (interactive)
      (unwind-protect
          ;; Group functions together to avoid inconsistent state on quit
          (atomic-change-group
            (let* (beg
                   end
                   (region-text
                    (cond
                     ((region-active-p)
                      (setq beg (set-marker (make-marker) (region-beginning)))
                      (setq end (set-marker (make-marker) (region-end)))
                      (org-link-display-format (buffer-substring-no-properties beg end)))
                     ((thing-at-point 'symbol)
                      (let ((bounds (bounds-of-thing-at-point 'symbol)))
                        (setq beg (set-marker (make-marker) (car bounds)))
                        (setq end (set-marker (make-marker) (cdr bounds)))
                        (org-link-display-format (buffer-substring-no-properties beg end))))))
                   (node (org-roam-node-read region-text filter-fn))
                   (description (or region-text
                                    (org-roam-node-formatted node))))
              (if (org-roam-node-id node)
                  (progn
                    (when region-text
                      (delete-region beg end)
                      (set-marker beg nil)
                      (set-marker end nil))
                    (let ((id (org-roam-node-id node)))
                      (insert (org-link-make-string
                               (concat "id:" id)
                               description))
                      (run-hook-with-args 'org-roam-post-node-insert-hook
                                          id
                                          description)))
                (org-roam-capture-
                 :node node
                 :info info
                 :templates templates
                 :props (append
                         (when (and beg end)
                           (list :region (cons beg end)))
                         (list :link-description description
                               :finalize 'insert-link))))))
        (deactivate-mark)))

    (advice-add #'org-roam-node-insert :override #'fr/org-roam-node-insert)

    (advice-add #'org-roam-tag-remove :after (fr/ignore-args #'org-save-all-org-buffers))
    (advice-add #'org-roam-tag-add :after (fr/ignore-args #'org-save-all-org-buffers))))

(use-package! org-mem
  :when (modulep! :lang org +mem)
  :after org
  :config
  (setopt org-roam-db-update-on-save nil)
  (setopt org-mem-roamy-do-overwrite-real-db t)
  (org-mem-roamy-db-mode t)

  ;; Disable Doom's additional syncs from `+org-init-roam-h'
  (after! org-roam
    (setopt org-mem-watch-dirs (list org-roam-directory))
    (org-roam-db-autosync-disable)

    (undefadvice! +org-roam-try-init-db-a (&rest _)
      :before #'org-roam-db-query)))

(use-package! websocket
  :after org-roam)

(use-package! org-roam-ui
  :after org-roam
  :config
  (setopt org-roam-ui-sync-theme t)
  (setopt org-roam-ui-follow t)
  (setopt org-roam-ui-update-on-save t)
  (setopt org-roam-ui-open-on-start t))

(use-package! consult-org-roam
  :when (and (modulep! :lang org +roam)
             (modulep! :completion vertico))
  :after org-roam
  :config
  (consult-org-roam-mode 1)

  (when (executable-find "rg")
    (setopt consult-org-roam-grep-func #'consult-ripgrep))

  (map! :leader
        :prefix "n"
        (:prefix "r"
         :desc "Search roam" "s" #'consult-org-roam-search
         :desc "Find backlinks" "b" #'consult-org-roam-backlinks
         :desc "Find forward-links" "B" #'consult-org-roam-forward-links
         :desc "Sync database" "S" #'org-roam-db-sync)))

(use-package! org-super-agenda
  :when (modulep! :lang org +super)
  :hook (org-agenda-mode . org-super-agenda-mode))

(use-package! org-edna
  :when (modulep! :lang org)
  :after org
  :hook (doom-after-init . org-edna-mode)
  :config
  (dolist (prop '("TRIGGER" "BLOCKER"))
    (add-to-list 'org-default-properties prop)))

(use-package! org-contacts
  :when (modulep! :lang org +contacts)
  :after org
  :custom
  (org-contacts-files (list (file-name-concat org-directory "contacts.org")))
  :config
  (setopt org-capture-templates
          (append org-capture-templates
                  `(("c" "Contacts" entry
                     (file ,(car org-contacts-files))
                     "* %(org-contacts-template-name)
:PROPERTIES:
:EMAIL: %(org-contacts-template-email)
:PHONE: %^{Phone}
:NICKNAME: %^{Nickname}
:BIO: %^{Bio}
:ADDRESS: %^{Address}
:BIRTHDAY: %^{Birthday}u
:END:"))))

  (when (modulep! :email mu4e)
    (after! mu4e
      (setq mu4e-org-contacts-file (car org-contacts-files))
      (add-to-list 'mu4e-headers-actions
                   '("org-contact-add" . mu4e-action-add-org-contact) t)
      (add-to-list 'mu4e-view-actions
                   '("org-contact-add" . mu4e-action-add-org-contact) t)))

  ;; Reduce count results for vertico
  (advice-add 'org-contacts :around
              (lambda (orig &rest args)
                (let ((vertico-count 5))
                  (apply orig args))))

  ;; Reset cache
  (advice-add 'org-contacts :before #'org-contacts--candidates-cache-reset)

  ;; Unnecessary variable
  (makunbound 'org-contacts-ahead-space-padding)

  ;; INFO: Corrected the work and improved it
  (defadvice! fr/org-contacts--candidate (headline)
    "Return candidate string from Org HEADLINE epom element node."
    :override #'org-contacts--candidate
    (let* ((org-contacts-icon-size 32)
           (contact-name (org-element-property :raw-value headline))
           (tags (let ((pos (org-element-property :begin headline)))
                   (org-with-point-at pos
                     (split-string (or (org-entry-get nil "ALLTAGS") "") ":" t))))
           (properties (org-entry-properties headline 'standard))
           ;; avatar
           (avatar-image-path
            (when-let* ((avatar-value (org-entry-get headline "AVATAR"))
                        (avatar-link-path (cond
                                           ((or (string-match org-link-bracket-re avatar-value)
                                                (string-match org-link-any-re avatar-value))
                                            (when-let* ((link-internal (or (match-string 1 avatar-value) (match-string 2 avatar-value)))
                                                        (_ (and (or (string-prefix-p "file:" link-internal)
                                                                    (string-prefix-p "attachment:" link-internal))
                                                                (seq-some
                                                                 (lambda (ext) (string-suffix-p ext link-internal))
                                                                 image-file-name-extensions))))
                                              (when (string-match "\\([file\\|attachment]\\):\\(.*\\)" link-internal)
                                                (match-string 2 link-internal))))
                                           ((string-match org-link-plain-re avatar-value)
                                            (match-string 2 avatar-value))
                                           ((string-match (concat (regexp-opt image-file-name-extensions) (rx line-end)) avatar-value)
                                            (match-string 0 avatar-value))))
                        (avatar-absolute-path (file-name-concat
                                               (or org-contacts-directory
                                                   (expand-file-name (file-name-directory (car org-contacts-files))))
                                               avatar-link-path))
                        (_ (org-file-image-p avatar-absolute-path))
                        (_ (file-exists-p avatar-absolute-path)))
              avatar-absolute-path))
           ;; Helper lambda for standard fields
           (field (lambda (prop label face)
                    (let ((val (org-entry-get headline prop)))
                      (when (and val (not (string-empty-p val)))
                        (concat (propertize (concat label ": ") 'face '(:foreground "SlateGray4" :height 90))
                                (propertize val 'face face))))))
           (nickname (funcall field org-contacts-nickname-property "nick"
                              '(:slant italic :foreground "DarkOliveGreen1")))
           (email (funcall field org-contacts-email-property "email"
                           '(:foreground "MediumPurple3")))
           (phone (funcall field "PHONE" "phone" '(:foreground "LightBlue")))
           (address (funcall field "ADDRESS" "address" '(:foreground "LightGreen")))
           (birthday (funcall field "BIRTHDAY" "birthday" '(:foreground "LightGoldenrod")))
           ;; Bio needs string-fill
           (bio (let ((val (org-entry-get headline "Bio")))
                  (when (and val (not (string-empty-p val)))
                    (concat (propertize "bio: " 'face '(:foreground "SlateGray4" :height 90))
                            (propertize (string-fill val
                                                     (or fill-column (abs org-tags-column) (- (window-width) 15)))
                                        'face '(:height 95))))))
           (info-parts (delq nil (list email phone address birthday bio)))
           (info (if info-parts (concat "\n" (mapconcat #'identity info-parts "\n")) "")))
      ;; Check if headline is a contact
      (when (seq-intersection org-contacts-identity-properties-list (mapcar 'car properties))
        (propertize
         (concat
          (if avatar-image-path
              (propertize " " 'display (create-image avatar-image-path nil nil
                                                     :ascent 30
                                                     :width org-contacts-icon-size))
            "")
          (propertize contact-name 'face '(:inherit org-level-1))
          (or (when nickname (concat " (" nickname ")")) "")
          (or (when tags (concat " " (propertize (concat "[" (string-join tags ":") "]")
                                                 'face '(:inherit org-tag)))) ""))
         'contact-name contact-name
         'annotation info)))))

(when (modulep! :app calendar)
  (defcustom fr/calfw-skip-habits t
    "When non-nil, skip habit tasks in calfw calendar view."
    :type 'boolean
    :group 'calfw-org)

  (defun fr/calfw-advice-skip-habits (orig-fun &rest args)
    "Advice to skip habit tasks in calfw calendar view."
    (if fr/calfw-skip-habits
        (let ((org-agenda-skip-function
               '(org-agenda-skip-entry-if 'regexp ":STYLE:.*habit")))
          (apply orig-fun args))
      (apply orig-fun args)))

  (after! calfw-org
    (advice-add 'calfw-org--collect-schedules-period :around #'fr/calfw-advice-skip-habits)))

(use-package! org-expose-emphasis-markers
  :hook (org-mode . org-expose-emphasis-markers-mode))

(use-package! corg
  :hook (org-mode . corg-setup))

(defun fr/corg--completion-context-p ()
  "Return non-nil when point is in a context handled by corg."
  (and (derived-mode-p 'org-mode)
       (let ((line (buffer-substring-no-properties
                    (line-beginning-position)
                    (line-end-position))))
         (or
          ;; Source, dynamic and call block headers.
          (let ((case-fold-search t))
            (string-match-p
             (rx line-start
                 (* blank)
                 "#+"
                 (or "begin_src" "begin:" "call:")
                 (or blank line-end))
             line))
          ;; Noweb references and their arguments inside source blocks.
          (and (org-in-src-block-p t)
               (let ((line-start (line-beginning-position))
                     (noweb-start
                      (regexp-quote org-babel-noweb-wrap-start)))
                 (or
                  (looking-back
                   (concat noweb-start (rx (* (any alnum "_-"))))
                   line-start)
                  (looking-back
                   (concat noweb-start
                           (rx (+ (any alnum "_-"))
                               (opt "[" (* (not "]")) "]")
                               "("
                               (* (not ")"))))
                   line-start))))))))

;; `corfu-auto' is only consulted when `corfu-mode' starts, so suppress
;; the deferred auto completion directly in corg contexts.
(after! corfu-auto
  (defadvice! fr/corfu-auto-skip-corg-context-a (fn &rest args)
    :around #'corfu-auto--complete-deferred
    (unless (fr/corg--completion-context-p)
      (apply fn args))))

(custom-theme-set-faces! 'doom-gruvbox
  '(markdown-header-face-1 :inherit outline-1)
  '(markdown-header-face-2 :inherit outline-2)
  '(markdown-header-face-3 :inherit outline-3)
  '(markdown-header-face-4 :inherit outline-4)
  '(markdown-header-face-5 :inherit outline-5)
  '(markdown-header-face-6 :inherit outline-6))

(when (modulep! :lang markdown)
  ;; Add strict rule only for README.md
  (setq auto-mode-alist (assoc-delete-all "/README\\(?:\\.md\\)?\\'" auto-mode-alist))
  (add-to-list 'auto-mode-alist '("/README\\.md\\'" . gfm-mode)))

(when (modulep! :lang qt)
  (defun +qt-common-config (mode)
    (when (modulep! :lang qt +lsp)
      (if (and (not (executable-find "qmlls"))
               (executable-find "qmlls6"))
          (set-eglot-client! mode '("qmlls6"))
        (set-eglot-client! mode '("qmlls")))
      (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append))))

(when (modulep! :lang web +tree-sitter)
  (setq-hook! '(css-mode-hook css-ts-mode-hook)
    indent-tabs-mode t
    tab-width 2
    css-indent-offset 2))

;; Use tabs for indentation
(setq-hook! 'sh-mode-hook
  indent-tabs-mode t
  tab-width 2)

(when (modulep! :lang sh +fish)
  (defun +fish-common-config (mode)
    (when (modulep! :lang sh +fish +lsp)
      (set-eglot-client! mode '("fish-lsp" "start"))
      (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append)

      (defun +fish-eglot-skip-semicolon (orig-fun &rest args)
        (unless (and (eq major-mode 'fish-mode) (= last-command-event 59))
          (apply orig-fun args)))
      (advice-add 'eglot--post-self-insert-hook :around #'+fish-eglot-skip-semicolon)))

  (use-package! fish-mode
    :config
    (+fish-common-config 'fish-mode))

  ;; Use tabs for indentation
  (setq-hook! 'fish-mode-hook
    indent-tabs-mode t
    tab-width 2))

(when (modulep! :editor evil +vimrc)
  (add-to-list 'auto-mode-alist '("tridactylrc\\'" . vimrc-mode)))

(when (modulep! :lang json)
  (when (modulep! :lang json +lsp)
    (add-hook 'jsonc-mode-local-vars-hook #'lsp! 'append))

  (add-to-list 'auto-mode-alist '("\\.jsonc\\'" . jsonc-mode))

  ;; Use tabs for indentation
  (setq-hook! '(json-mode-hook json-ts-mode-hook jsonc-mode-hook)
    indent-tabs-mode t
    tab-width 2
    js-indent-level 2))

(when (modulep! :lang python)
  (setopt python-check-command "ruff check")

  (map! :map python-base-mode-map
        :localleader
        :desc "Check" "c" #'python-check))

(use-package! eglot-python-preset
  :when (and (modulep! :tools lsp +eglot)
             (modulep! :lang python +lsp))
  :config
  (setopt eglot-python-preset-auto-setup nil)
  (setopt eglot-python-preset-lsp-server 'rass)
  (setopt eglot-python-preset-rass-tools '(ty ruff)))

(when (modulep! :lang lua)
  (add-to-list 'auto-mode-alist '("conky\\.conf\\'" . lua-mode))

  ;; Use tabs for indentation
  (setq-hook! '(lua-mode-hook lua-ts-mode-hook)
    indent-tabs-mode t
    tab-width 4
    lua-indent-level 4
    lua-ts-indent-offset 4)

  (when (modulep! :editor format)
    (after! apheleia
      (set-formatter! 'stylua
        '("stylua"
          "--search-parent-directories"
          "--stdin-filepath" filepath
          "-")))))

(setopt browse-url-text-browser (executable-find "cha"))

(after! eww
  (setopt eww-readable-urls '("lwn\\.net"))

  (setq-hook! 'eww-mode-hook doom-real-buffer-p t)

  (set-popup-rule! "^\\*.*eww\\*$"
    :actions '(fr/+popup-display-dynamic-side)
    :height .75 :width .5 :quit t :ttl nil :slot 1 :modeline t)
  (+popup-cleanup-rules-h)

  (defun fr/eww-browse-url-reuse-buffer (original-fn url &rest args)
    "If URL is already open in an EWW buffer, switch to it.
Otherwise call ORIGINAL-FN with URL and ARGS."
    (if-let ((buf (cl-find url (buffer-list)
                           :test 'string=
                           :key (lambda (b)
                                  (when (eq (buffer-local-value 'major-mode b) 'eww-mode)
                                    (with-current-buffer b
                                      (eww-current-url)))))))
        (pop-to-buffer buf)
      (apply original-fn url args)))

  (advice-add 'eww-browse-url :around #'fr/eww-browse-url-reuse-buffer)

  ;; IMHO, this is bad advice in my workflow
  (advice-remove 'eww #'+eww-open-in-fullscreen-if-interactive-a)

  (map! :map eww-mode-map
        [remap quit-window] nil ;; Delete remap to +eww/quit
        :n "Q" #'+eww/quit))

(setopt shr-color-visible-luminance-min 50)

(defcustom eww-urls '("www.opennet.ru" "lwn.net" "www.phoronix.com")
  "List of domains to open using EWW browser."
  :type '(repeat string)
  :group 'eww)

(defun fr/browse-url-function (url &rest args)
  "Open URL with EWW if the host matches a domain in `eww-urls',
otherwise open it with the default browser."
  (let ((host (url-host (url-generic-parse-url url))))
    (if (member host eww-urls)
        (eww-browse-url url)
      (apply #'browse-url-default-browser url args))))

(setopt browse-url-browser-function #'fr/browse-url-function)

(when (executable-find "rdrview")
  (after! eww
    (defcustom eww-rdrview-urls (regexp-opt '("www.opennet.ru" "www.phoronix.com"))
      "List of URLs to automatically enable `eww-rdrview-mode'."
      :type 'regexp
      :group 'eww)

    (define-minor-mode eww-rdrview-mode
      "Toggle whether to use `rdrview' to make EWW buffers more readable."
      :lighter " rdrview"
      (if eww-rdrview-mode
          (progn
            (setq eww-retrieve-command (list (executable-find "rdrview") "-T" "title,sitename,body" "-H"))
            (add-hook 'eww-after-render-hook #'eww-rdrview-update-title))
        (progn
          (setq eww-retrieve-command nil)
          (remove-hook 'eww-after-render-hook #'eww-rdrview-update-title))))

    (defun eww-rdrview-update-title ()
      "Change title key in `eww-data' with first line of buffer.
It should be the title of the web page as returned by `rdrview'."
      (save-excursion
        (goto-char (point-min))
        (plist-put eww-data :title (string-trim (thing-at-point 'line t))))
      (eww--after-page-change))

    (defun eww-rdrview-toggle-and-reload ()
      "Toggle `eww-rdrview-mode' and reload page in current EWW buffer."
      (interactive)
      (if eww-rdrview-mode (eww-rdrview-mode -1)
        (eww-rdrview-mode 1))
      (eww-reload))

    (defun eww-auto-rdrview ()
      "Enable `eww-rdrview-mode' only once for matching URLs."
      (let ((url (or (eww-current-url) "")))
        (when (and (string-match-p eww-rdrview-urls url)
                   (not eww-rdrview-mode))
          (eww-rdrview-toggle-and-reload))))

    (add-hook 'eww-after-render-hook #'eww-auto-rdrview)

    (defun fr/eww-readable (rdrview)
      "Toggle display of only the main \"readable\" parts of the current web page."
      (interactive "P" eww-mode)
      (if rdrview
          (eww-rdrview-toggle-and-reload)
        (eww-readable)))

    (map! :map eww-mode-map
          :n "R" #'fr/eww-readable)))

(when (modulep! :app rss)
  (defun fr/elfeed-open-and-update ()
    "Wrapper to load the `elfeed' db from disk before opening, force update search and feeds."
    (interactive)
    (elfeed)
    (revert-buffer)
    (elfeed-update))

  (after! elfeed
    (setopt elfeed-search-filter "@2week +unread +awesome -reddit ")
    (setopt elfeed-search-remain-on-entry '(browse show yank))
    (setopt elfeed-search-title-max-width 100)

    (set-popup-rule! "^\\*elfeed-entry"
      :actions '(fr/+popup-display-dynamic-side) :height .75 :width .5 :ttl 0 :slot 1 :modeline t)
    (+popup-cleanup-rules-h)

    (map! :map elfeed-show-mode-map
          :n "q" #'elfeed-kill-buffer
          :n [escape] #'elfeed-kill-buffer
          :n [return] #'elfeed-show-visit)

    (map! :map elfeed-search-mode-map
          :n "R" #'elfeed-update
          :n [tab] #'elfeed-search-show-entry
          (:localleader
           :desc "Update feeds" "u" #'elfeed-update))))

(when (modulep! :app rss +org)
  (after! elfeed-org
    ;; INFO: https://github.com/remyhonig/elfeed-org/issues/99
    (defadvice! fix/rmh-elfeed-org-import-trees (tree-id)
      "Get trees with `:ID:' property or tag of value TREE-ID.
Return trees with TREE-ID as the value of the id property or
with a tag of the same value. Setting an `:ID:' property is not
recommended but I support it for backward compatibility of
current users."
      :override #'rmh-elfeed-org-import-trees
      (org-element-map
          (org-element-parse-buffer)
          'headline
        (lambda (h)
          (when (or (member tree-id (org-get-tags h))
                    (equal tree-id (org-element-property :ID h)))
            h))))))

(when (modulep! :email mu4e)
  ;; Advice must exist before Doom's `after! mu4e' calls the function.
  (defadvice! fr/mu4e-initialise-icons-a (&rest _)
    :after #'+mu4e-initialise-icons
    (setopt mu4e-use-fancy-chars t)
    (setq mu4e-modeline-all-clear     (cons "C:" (+mu4e-normalised-icon "nf-md-email_off" :set "mdicon" :height 1.0 :space-right t))   ; 󱏣
          mu4e-modeline-all-read      (cons "R:" (+mu4e-normalised-icon "nf-md-email_check" :set "mdicon" :height 1.0 :space-right t)) ; 󰪱
          mu4e-modeline-new-items     (cons "N:" (+mu4e-normalised-icon "nf-md-email_sync" :set "mdicon" :height 1.0 :space-right t))  ; 󱋇
          mu4e-modeline-unread-items  (cons "U:" (+mu4e-normalised-icon "nf-md-email_alert" :set "mdicon" :height 1.0 :space-right t)) ; 󰛏
          mu4e-headers-attach-mark    (cons "a"  (+mu4e-normalised-icon "nf-md-attachment" :set "mdicon" :color "silver"))             ; 󰁦
          mu4e-headers-calendar-mark  (cons "c"  (+mu4e-normalised-icon "nf-cod-calendar" :set "codicon"))                             ; 
          mu4e-headers-draft-mark     (cons "d"  (+mu4e-normalised-icon "nf-fa-pencil"))                                               ; 
          mu4e-headers-encrypted-mark (cons "e"  (+mu4e-normalised-icon "nf-cod-lock" :set "codicon"))                                 ; 
          mu4e-headers-flagged-mark   (cons "F"  (+mu4e-normalised-icon "nf-md-flag_outline" :set "mdicon"))                           ; 󰈽
          mu4e-headers-list-mark      (cons "l"  (+mu4e-normalised-icon "nf-fa-list"))                                                 ; 
          mu4e-headers-new-mark       (cons "n"  (+mu4e-normalised-icon "nf-md-new_box" :set "mdicon" :height 0.95))                   ; 󰎔
          mu4e-headers-passed-mark    (cons "P"  (+mu4e-normalised-icon "nf-oct-arrow_right" :set "octicon"))                          ; 
          mu4e-headers-personal-mark  (cons "p"  (+mu4e-normalised-icon "nf-fa-user_o"))                                               ; 
          mu4e-headers-replied-mark   (cons "r"  (+mu4e-normalised-icon "nf-fa-reply"))                                                ; 
          mu4e-headers-seen-mark      (cons "s"  "")
          mu4e-headers-signed-mark    (cons "S"  (+mu4e-normalised-icon "nf-md-shield_outline" :set "mdicon"))                         ; 󰒙
          mu4e-headers-trashed-mark   (cons "t"  (+mu4e-normalised-icon "nf-fa-trash_o"))                                              ; 
          mu4e-headers-unread-mark    (cons "u"  (+mu4e-normalised-icon "nf-fa-eye_slash" :v-adjust 0.05))))                           ; 

  (after! mu4e
    (setopt mu4e-attachment-dir "~/Downloads/mu4e")
    (setopt mu4e-update-interval 300)
    (setopt mu4e-notification-support nil)
    (setopt mu4e-main-hide-personal-addresses t)
    (setopt sendmail-program (executable-find "msmtp"))
    (setopt message-send-mail-function #'message-send-mail-with-sendmail)
    (setopt message-sendmail-f-is-evil t)
    (setopt send-mail-function #'sendmail-send-it)
    (setopt doom-modeline-mu4e t)

    (setopt mu4e-bookmarks
            '((:name "Unread messages"
               :query "maildir:/gmail/inbox AND (flag:new OR flag:unread)"
               :favorite t
               :hide-if-no-unread t
               :key ?u)
              (:name "Today's messages"
               :query "date:today..now"
               :key ?t)
              (:name "Last 7 days"
               :query "date:7d..now"
               :hide-unread t
               :key ?w)
              (:name "Messages with images"
               :query "mime:image/*"
               :key ?p)))

    (when (modulep! :email mu4e +gmail)
      ;; don't need to run cleanup after indexing for gmail
      (setopt mu4e-index-cleanup nil)
      ;; because gmail uses labels as folders we can use lazy check since
      ;; messages don't really "move"
      (setopt mu4e-index-lazy-check t))

    (when (modulep! :email mu4e +org)
      (setq +mu4e-compose-org-msg-toggle-next nil))

    ;; Adding emails to the agenda.
    ;; Perfect for when you see an email you want to reply to
    ;; later, but don't want to forget about.
    ;; Adapted from doomemacs/modules@68a8e81.
    (defadvice! fr/mu4e-capture-msg-to-agenda (arg)
      "Refile a message and add a entry in `+org-capture-emails-file' with a
deadline.  Default deadline is today.  With one prefix, deadline
is tomorrow.  With two prefixes, select the deadline."
      :override #'+mu4e/capture-msg-to-agenda
      (interactive "p")
      (let ((sec "^* Email")
            (msg (mu4e-message-at-point)))
        (when msg
          ;; put the message in the agenda
          (with-current-buffer (find-file-noselect
                                (expand-file-name +org-capture-emails-file org-directory))
            (save-excursion
              ;; find header section
              (goto-char (point-min))
              (when (re-search-forward sec nil t)
                (let (org-M-RET-may-split-line
                      (lev (org-outline-level))
                      (folded-p (invisible-p (line-end-position)))
                      (from (plist-get msg :from)))
                  (when (consp (car from)) ; Occurs when using mu4e 1.8+.
                    (setq from (car from)))
                  (unless (keywordp (car from)) ; If using mu4e <= 1.6.
                    (setq from (list :name (or (caar from) (cdar from)))))
                  ;; place the subheader
                  (when folded-p (show-branches))   ; unfold if necessary
                  (org-end-of-meta-data)            ; skip property drawer
                  (org-insert-todo-heading 1)       ; insert a todo heading
                  (when (= (org-outline-level) lev) ; demote if necessary
                    (org-do-demote))
                  ;; insert message, context tag, created time and deadline
                  (insert (concat "[#B] Respond to "
                                  "[[mu4e:msgid:"
                                  (plist-get msg :message-id) "]["
                                  (truncate-string-to-width
                                   (plist-get from :name) 25 nil nil t)
                                  " - "
                                  (truncate-string-to-width
                                   (plist-get msg :subject) 80 nil nil t)
                                  "]]. "))
                  (org-set-tags-to "@email")
                  (org-deadline nil
                                (cond ((= arg 1) (format-time-string "%Y-%m-%d"))
                                      ((= arg 4) "+1d")))
                  (org-set-property "CREATED" (format-time-string "[%Y-%m-%d %a %H:%M]"))
                  (org-update-parent-todo-statistics)

                  ;; blank-line
                  ;; (goto-char (org-entry-end-position))
                  ;; (newline)

                  ;; refold as necessary
                  ;; (if folded-p
                  ;;     (progn
                  ;;       (org-up-heading-safe)
                  ;;       (hide-subtree))
                  ;;   (hide-entry))
                  ))))
          ;; refile the message and update
          ;; (cond ((eq major-mode 'mu4e-view-mode)
          ;;        (mu4e-view-mark-for-refile))
          ;;       ((eq major-mode 'mu4e-headers-mode)
          ;;        (mu4e-headers-mark-for-refile)))
          (message "Refiled \"%s\" and added to the agenda for %s"
                   (truncate-string-to-width
                    (plist-get msg :subject) 40 nil nil t)
                   (cond ((= arg 1) "today")
                         ((= arg 4) "tomorrow")
                         (t         "later"))))))

    (map! :map mu4e-main-mode-map
          :n "q" (lambda () (interactive) (mu4e-quit t))
          :n "Q" #'mu4e-quit))

  (set-email-account! "fresteinart@gmail.com"
                      '((mu4e-sent-folder       . "/gmail/sent")
                        (mu4e-drafts-folder     . "/gmail/drafts")
                        (mu4e-trash-folder      . "/gmail/trash")
                        (mu4e-refile-folder     . "/gmail/all")
                        (mu4e-maildir-shortcuts . (("/gmail/inbox" . ?i)
                                                   ("/gmail/important" . ?I)
                                                   ("/gmail/starred" . ?s)
                                                   ("/gmail/sent" . ?S)
                                                   ("/gmail/drafts" . ?d)
                                                   ("/gmail/all" . ?a)
                                                   ("/gmail/spam" . ?t)
                                                   ("/gmail/trash" . ?T)))
                        (smtpmail-smtp-user     . "fresteinart@gmail.com")
                        (user-mail-address      . "fresteinart@gmail.com")
                        (mu4e-compose-signature . "Frestein"))
                      t)

  (defun mu4e-process-running-p ()
    "Check if mu process is running."
    (not (string-equal (shell-command-to-string "pgrep -x mu") "")))

  (unless (mu4e-process-running-p)
    (if (daemonp)
        (add-hook! doom-first-input
          (let ((current (current-buffer)))
            (mu4e 'no-popup)
            (switch-to-buffer current)))
      (add-hook! doom-init-ui (mu4e 'no-popup)))))

(defun fr/telega-stamp (&optional source-directory)
  "Return the expected build stamp for telega's native server.
SOURCE-DIRECTORY defaults to the straight package repository."
  (let ((source (or source-directory
                    (fr/native-module-source-directory "telega.el"))))
    (format "tdjson=%s\nemacs=%s\ntelega=%s\nserver-min=%s\nsource=%s\n"
            (fr/native-module-pkg-version "tdjson")
            emacs-version
            telega-version
            telega-server-min-version
            (fr/native-module-source-fingerprint
             source '("Makefile" "server")))))

(defun fr/telega--stage-source (source directory)
  "Copy telega server build inputs from SOURCE into DIRECTORY."
  (make-directory directory t)
  (copy-file (expand-file-name "Makefile" source)
             (expand-file-name "Makefile" directory) t)
  (let ((server (expand-file-name "server" directory)))
    (when (file-exists-p server)
      (delete-directory server t))
    (copy-directory (expand-file-name "server" source)
                    server nil t t)))

(defun fr/telega-server-usable-p ()
  "Return non-nil if telega-server is current and can run."
  (let* ((directory (fr/native-module-directory "telega"))
         (program (expand-file-name telega-server-command
                                    telega-directory)))
    (and (fr/native-module-stamp-matches-p directory (fr/telega-stamp))
         (file-executable-p program)
         (let ((default-directory "/"))
           (ignore-errors
             (zerop (call-process program nil nil nil "-h")))))))

(defun fr/telega-rebuild-server ()
  "Stage and synchronously rebuild telega-server."
  (let* ((directory (fr/native-module-directory "telega"))
         (source (fr/native-module-source-directory "telega.el")))
    (fr/telega--stage-source source directory)
    (let ((stamp (fr/telega-stamp directory)))
      (save-window-excursion
        (let ((telega--lib-directory directory))
          (telega-server-build "")))
      (fr/native-module-write-stamp directory stamp))))

(defun fr/telega-server-ensure-build-a (fn &rest args)
  "Ensure telega-server is current, rebuilding if needed.
Defer to FN with ARGS when using a dockerized telega-server."
  (if telega-use-docker
      (apply fn args)
    (unless (fr/telega-server-usable-p)
      (fr/telega-rebuild-server))
    (let ((default-directory "/")
          (exec-path (cons telega-directory exec-path)))
      (or (executable-find telega-server-command)
          (error "`%s' not found in exec-path" telega-server-command)))))

(when (modulep! :app telega)
  ;; Autostart
  (fr/start-telega-in-background)

  (after! telega
    (advice-add 'telega-server--ensure-build :around
                #'fr/telega-server-ensure-build-a)

    ;; Use MTProto TgWsProxy
    (when (fboundp 'fr/telega-add-proxy-tgwsproxy)
      (fr/telega-add-proxy-tgwsproxy t))

    ;; Ignore messages from blocked senders.
    ;; (add-hook 'telega-msg-ignore-predicates
    ;;           (telega-match-gen-predicate 'msg '(sender is-blocked)))
    ))

(when (modulep! :app xmpp)
  (after! jabber
    (when (modulep! :tools pass +auth)
      (defun fr/jabber-set-accout ()
        (setq jabber-account-list
              `(("frestein@jabber.ru"
                 (:password . ,(auth-source-pass-get 'secret "social/jabber.ru/fresteinart@gmail.com"))))))

      (if (daemonp)
          (add-hook! doom-first-input (fr/jabber-set-accout))
        (add-hook! doom-init-ui (fr/jabber-set-accout))))))

(when (modulep! :app pomm)
  (setopt pomm-work-period 30)
  (setopt pomm-long-break-period 30)
  (setopt pomm-short-break-period 8))

(when (modulep! :tools biome)
  (after! biome
    (setopt biome-query-coords
            '(("Saint-Petersburg, Russia" 59.938732 30.316229)
              ("Mednogorsk, Russia" 51.404944 57.580314)))))

(when (modulep! :tools fj)
  (after! fj
    (setopt fj-user "Frestein")

    (when (modulep! :tools pass +auth)
      (setopt fj-token-use-auth-source nil)

      (defun fr/fj-set-token ()
        (setq fj-token (auth-source-pass-get 'secret "work/git/codeberg.org/api/frestein@tuta.io/fj.el")))

      (if (daemonp)
          (add-hook! doom-first-input (fr/fj-set-token))
        (add-hook! doom-init-ui (fr/fj-set-token))))))
