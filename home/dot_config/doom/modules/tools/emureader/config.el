;;; tools/emureader/config.el -*- lexical-binding: t; -*-

(use-package! emureader
  :config
  (let ((repo (expand-file-name "straight/repos/emureader" doom-local-dir)))
    (setq emureader-directory repo
          emureader-module (expand-file-name (concat "emureader-dyn" module-file-suffix)
                                             repo)))
  :hook (emureader-mode . (lambda () (hl-line-mode 0))))
