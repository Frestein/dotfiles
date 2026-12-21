;;; fr-qml.el -*- lexical-binding: t; -*-

(when (modulep! :lang qt)
  (defun +qt-common-config (mode)
    (when (modulep! :lang qt +lsp)
      (if (and (not (executable-find "qmlls"))
               (executable-find "qmlls6"))
          (set-eglot-client! mode '("qmlls6"))
        (set-eglot-client! mode '("qmlls")))
      (add-hook (intern (format "%s-local-vars-hook" mode)) #'lsp! 'append))))
