;;; fr-languages.el -*- lexical-binding: t; -*-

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
