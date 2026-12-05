;;; tools/agent/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/agent-shell (&optional arg)
  "Start or reuse agent shell without DWIM.
With universal prefix ARG, call `agent-shell' with DWIM context."
  (interactive "P")
  (if arg
      (agent-shell arg)
    (let ((agent-shell-context-sources nil))
      (agent-shell))))

;;;###autoload
(defun fr/agent-shell-new-shell-choose-agent (&optional arg)
  "Start a new agent shell and choose the agent without DWIM.
With universal prefix ARG, use DWIM context."
  (interactive "P")
  (let ((agent-shell-preferred-agent-config nil)
        (agent-shell-context-sources (if arg agent-shell-context-sources nil)))
    (agent-shell '(4))))

;;;###autoload
(defun fr/agent--init-map-h ()
  "Initialize agent-shell keybindings."
  (map! :leader
        (:prefix ("a" . "agent")
         :desc "Agent shell" "a" #'fr/agent-shell
         :desc "New shell" "n" #'fr/agent-shell-new-shell-choose-agent
         :desc "Toggle agent shell" "t" #'agent-shell-toggle))

  (map! :map agent-shell-mode-map
        :n "gt" #'agent-shell-set-session-thought-level
        :n "gT" #'agent-shell-open-transcript
        :n "gb" #'agent-shell-switch-buffer)

  (map! :map agent-shell-mode-map
        :localleader
        :desc "Session model" "v" #'agent-shell-set-session-model
        :desc "Thought level" "t" #'agent-shell-set-session-thought-level
        :desc "Session mode" "m" #'agent-shell-set-session-mode
        :desc "Session config option" "s" #'agent-shell-set-session-config-option
        :desc "Queue prompt" "q" #'agent-shell-prompt-queue
        :desc "Remove queued prompt" "Q" #'agent-shell-prompt-queue-remove
        :desc "Resume prompt queue" "r" #'agent-shell-prompt-queue-resume
        :desc "Compose prompt" "c" #'agent-shell-prompt-compose
        :desc "Switch buffer" "b" #'agent-shell-switch-buffer
        :desc "Agent shell help" "h" #'agent-shell-help-menu))
