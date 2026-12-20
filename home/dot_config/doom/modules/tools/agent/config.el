;;; tools/agent/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(use-package! agent-shell
  :hook ((agent-shell-mode . abbrev-mode))
  :config
  (setopt agent-shell-preferred-agent-config 'opencode)
  (setopt agent-shell-opencode-default-session-mode-id "plan")
  (setopt agent-shell-session-restore-verbosity 'full)
  (setopt agent-shell-header-style 'text)
  (setopt agent-shell-show-welcome-message nil)
  (setopt fr/agent-shell-notification-open-function 'switch-to-buffer)
  (setopt agent-shell-screenshot-command
          '("grimblast" "save" "area"))
  ;; Opt in to ACP elicitation forms so agents expose their question/ask tools.
  ;; This is a defvar rather than a defcustom, so setq is required.
  (setq agent-shell-elicitation--experimental-feature-enabled t)

  (defun fr/agent-shell-mistral-vibe-make-config ()
    "Create Mistral Vibe config using `vibe-acp' with CLI auth."
    (agent-shell-make-agent-config
     :identifier 'mistral-vibe
     :mode-line-name "Mistral Vibe"
     :buffer-name "Mistral Vibe"
     :shell-prompt "Vibe> "
     :shell-prompt-regexp "Vibe> "
     :welcome-function #'agent-shell-mistral--welcome-message
     :icon-name "mistral.png"
     :client-maker
     (lambda (buffer)
       (agent-shell--make-acp-client
        :command (car agent-shell-mistral-acp-command)
        :command-params (cdr agent-shell-mistral-acp-command)
        :environment-variables agent-shell-mistral-environment
        :context-buffer buffer))
     :default-model-id (lambda () agent-shell-mistral-default-model-id)
     :default-session-mode-id (lambda () agent-shell-mistral-default-session-mode-id)
     :install-instructions "See https://github.com/mistralai/mistral-vibe for installation."))

  (setopt agent-shell-agent-configs
          (list #'agent-shell-opencode-make-agent-config
                #'fr/agent-shell-mistral-vibe-make-config))

  (setq-hook! 'agent-shell-mode-hook
    fr/auto-abbrev-table fr/text-auto-abbrev-table)

  (after! text-mode
    (abbrev-table-put agent-shell-mode-abbrev-table
                      :parents (list text-mode-abbrev-table))))

(after! ibuffer-projectile
  (defun fr/agent-shell--ibuffer-projectile-root-a (orig buf)
    "Group agent-shell BUF by the project of its `default-directory'."
    (or (funcall orig buf)
        (with-current-buffer buf
          (when (derived-mode-p 'agent-shell-mode)
            (when-let* ((root (ignore-errors
                                (projectile-project-root default-directory))))
              (cons (projectile-project-name root) root))))))

  (advice-add #'ibuffer-projectile-root :around
              #'fr/agent-shell--ibuffer-projectile-root-a))

(add-hook! doom-after-modules-config :append #'fr/agent--init-map-h)
(add-hook! 'agent-shell-mode-hook :append #'fr/agent--init-map-h)
(add-hook! 'agent-shell-mode-hook :append #'fr/agent-shell--notifications-setup)
