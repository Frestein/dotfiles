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
  "Initialize agent-shell mappings."
  (map! :leader
        (:prefix ("a" . "agent")
         :desc "Agent shell" "a" #'fr/agent-shell
         :desc "New shell" "n" #'fr/agent-shell-new-shell-choose-agent
         :desc "Toggle agent shell" "t" #'agent-shell-toggle))

  (map! :map agent-shell-mode-map
        :n "gT" #'agent-shell-set-session-thought-level
        :n "gb" #'agent-shell-switch-buffer)

  (map! :map agent-shell-mode-map
        :localleader
        "h" #'agent-shell-help-menu))
