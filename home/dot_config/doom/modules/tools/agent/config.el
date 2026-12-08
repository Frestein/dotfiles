;;; tools/agent/config.el -*- lexical-binding: t; -*-

(use-package! agent-shell
  :config
  (setopt agent-shell-preferred-agent-config 'opencode)
  (setopt agent-shell-session-restore-verbosity 'full)
  (setopt agent-shell-header-style 'text)
  (setopt agent-shell-show-welcome-message nil)
  (setopt agent-shell-screenshot-command
          '("grimblast" "save" "area"))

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
                #'fr/agent-shell-mistral-vibe-make-config)))

(add-hook! doom-after-modules-config :append #'fr/agent--init-map-h)
(add-hook! 'agent-shell-mode-hook :append #'fr/agent--init-map-h)
