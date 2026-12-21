;;; fr-doom.el -*- lexical-binding: t; -*-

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

(defun fr/use-symbol-font-for-nerd-glyphs-h ()
  "Use `doom-symbol-font' for Nerd Font private-use glyphs."
  ;; Doom maps these ranges to "Symbols Nerd Font Mono", whose glyphs are
  ;; smaller than the line height of `doom-font'.
  (dolist (range '((#xe000 . #xf8ff) (#xf0000 . #xfffff)))
    (set-fontset-font t range doom-symbol-font)))

(add-hook 'after-setting-font-hook #'fr/use-symbol-font-for-nerd-glyphs-h)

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

(setopt which-key-idle-delay 0.2)
(setopt which-key-idle-secondary-delay 0.0)
(setopt which-key-separator " ➜ ")
(setopt which-key-ellipsis "…")
(setopt which-key-max-description-length 40)

;; BUG: https://github.com/justbur/emacs-which-key/issues/345
;; (setopt which-key-show-operator-state-maps t)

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
