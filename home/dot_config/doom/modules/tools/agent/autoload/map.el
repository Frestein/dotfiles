;;; tools/agent/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/agent-shell (&optional arg)
  "Start or reuse agent shell without DWIM.
With universal prefix ARG, call `agent-shell' with DWIM context."
  (interactive "P")
  (require 'agent-shell)
  (if arg
      (agent-shell arg)
    (let ((agent-shell-context-sources nil))
      (agent-shell))))

;;;###autoload
(defun fr/agent-shell-new-shell-choose-agent (&optional arg)
  "Start a new agent shell and choose the agent without DWIM.
With universal prefix ARG, use DWIM context."
  (interactive "P")
  (require 'agent-shell)
  (let ((agent-shell-preferred-agent-config nil)
        (agent-shell-context-sources (if arg agent-shell-context-sources nil)))
    (agent-shell '(4))))

;;;###autoload
(defun fr/agent-shell-switch-buffer ()
  "Switch to an agent-shell buffer, showing its project, state, session mode, model, and title."
  (interactive)
  (let* ((buffers (or (agent-shell-buffers)
                      (user-error "No agent-shell buffers")))
         (entries
          (mapcar
           (lambda (buffer)
             (with-current-buffer buffer
               (list (cons :buffer buffer)
                     (cons :name (or (map-elt agent-shell--state :base-buffer-name)
                                     (buffer-name buffer)))
                     (cons :prefix (agent-shell--buffer-name-prefix
                                    (map-nested-elt agent-shell--state
                                                    '(:agent-config :buffer-name))))
                     (cons :icon (when agent-shell-show-config-icons
                                   (agent-shell--config-icon
                                    :config (agent-shell-get-config buffer))))
                     (cons :status (symbol-name (agent-shell-status)))
                     (cons :mode (or (agent-shell-get-mode-name agent-shell--state)
                                     ""))
                     (cons :model (agent-shell-get-model-name agent-shell--state))
                     (cons :title (string-trim
                                   (car (split-string
                                         (or (map-nested-elt
                                              agent-shell--state
                                              '(:session :title))
                                             "")
                                         "\n")))))))
           buffers))
         (display-name (lambda (entry)
                         (string-remove-prefix (or (map-elt entry :prefix) "")
                                               (map-elt entry :name))))
         (name-width (apply #'max
                            (mapcar (lambda (entry)
                                      (length (funcall display-name entry)))
                                    entries)))
         (status-width (apply #'max
                              (mapcar (lambda (entry)
                                        (length (map-elt entry :status)))
                                      entries)))
         (mode-width (apply #'max
                            (mapcar (lambda (entry)
                                      (length (map-elt entry :mode)))
                                    entries)))
         (model-width (apply #'max
                             (mapcar (lambda (entry)
                                       (length (or (map-elt entry :model) "")))
                                     entries)))
         (choices
          (mapcar
           (lambda (entry)
             (cons (propertize
                    (concat
                     (string-pad
                      (propertize (funcall display-name entry)
                                  'face 'agent-shell-buffer-name)
                      (1+ name-width))
                     (string-pad
                      (propertize (map-elt entry :status)
                                  'face (pcase (map-elt entry :status)
                                          ("busy" 'agent-shell-warning)
                                          ("blocked" 'agent-shell-error)
                                          (_ 'agent-shell-success)))
                      (1+ status-width))
                     (string-pad
                      (propertize (map-elt entry :mode)
                                  'face 'agent-shell-session-mode)
                      (1+ mode-width))
                     (when (> model-width 0)
                       (string-pad
                        (propertize (or (map-elt entry :model) "")
                                    'face 'agent-shell-model)
                        (1+ model-width)))
                     (propertize
                      (if (> (length (map-elt entry :title)) 50)
                          (concat (substring (map-elt entry :title) 0 47) "...")
                        (map-elt entry :title))
                      'face 'agent-shell-session-title))
                    'agent-shell--icon (map-elt entry :icon))
                   (map-elt entry :buffer)))
           entries)))
    (let* ((table (lambda (string pred action)
                    (if (eq action 'metadata)
                        '(metadata
                          (display-sort-function . identity)
                          (cycle-sort-function . identity)
                          (affixation-function
                           . agent-shell--icon-affixation))
                      (complete-with-action
                       action (mapcar #'car choices)
                       (or string "") pred))))
           (state (and (fboundp 'consult--read)
                       (fboundp 'consult--buffer-state)
                       (consult--buffer-state)))
           (selection
            (if state
                (consult--read
                 table
                 :prompt "Switch to agent-shell buffer: "
                 :require-match t
                 :sort nil
                 :preview-key 'any
                 :state (lambda (action candidate)
                          (funcall state action
                                   (cdr (assoc-string candidate choices)))))
              (completing-read "Switch to agent-shell buffer: " table nil t))))
      (switch-to-buffer
       (or (cdr (assoc-string selection choices))
           (user-error "Nothing selected"))))))

;;;###autoload
(defun fr/agent-shell-goto-prompt ()
  "Move point to the end of the agent-shell input area."
  (interactive)
  (goto-char (point-max)))

;;;###autoload
(defun fr/agent-shell-ret ()
  "Submit the prompt only when point is in the input area.
Activate a link or button at point, and otherwise fall back to `evil-ret',
so a stray RET in the transcript cannot send a prompt."
  (interactive)
  (let ((action (let ((map (get-char-property (point) 'keymap)))
                  (and (keymapp map) (lookup-key map (kbd "RET"))))))
    (cond
     ((agent-shell--point-in-live-input-p)
      (call-interactively #'evil-collection-agent-shell-submit))
     ((commandp action) (call-interactively action))
     ((button-at (point)) (call-interactively #'push-button))
     (t (call-interactively #'evil-ret)))))

;;;###autoload
(defun fr/agent--init-map-h ()
  "Initialize agent-shell keybindings."
  (map! :leader
        (:prefix ("a" . "agent")
         :desc "Agent shell" "a" #'fr/agent-shell
         :desc "Select buffer" "b" #'fr/agent-shell-switch-buffer
         :desc "New shell" "n" #'fr/agent-shell-new-shell-choose-agent
         :desc "Toggle agent shell" "t" #'agent-shell-toggle))

  (map! :map agent-shell-mode-map
        :desc "Submit from input" :n "RET" #'fr/agent-shell-ret
        :desc "Go to prompt" :n "G" #'fr/agent-shell-goto-prompt
        :desc "Go to prompt" :n "S-RET" #'fr/agent-shell-goto-prompt
        :n "S-<return>" #'fr/agent-shell-goto-prompt)

  (map! :map agent-shell-mode-map
        :desc "Send clipboard image" :n "Zc" #'agent-shell-send-clipboard-image
        :desc "Send file" :n "Zf" #'agent-shell-send-file
        :desc "Thought level" :n "gt" #'agent-shell-set-session-thought-level
        :desc "Open transcript" :n "gT" #'agent-shell-open-transcript
        :desc "Switch buffer" :n "gb" #'fr/agent-shell-switch-buffer)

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
        :desc "Switch buffer" "b" #'fr/agent-shell-switch-buffer
        :desc "Agent shell help" "h" #'agent-shell-help-menu))
