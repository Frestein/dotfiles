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
(defun fr/agent-shell-switch-buffer ()
  "Switch to an agent-shell buffer, showing its project, state, activity, mode, model, title, and location."
  (interactive)
  (require 'agent-shell)
  (let* ((buffers (or (agent-shell-buffers)
                      (user-error "No agent-shell buffers")))
         (rows
          (mapcar
           (lambda (row)
             (with-current-buffer (map-elt row :buffer)
               (append row
                       (list (cons :mode (or (agent-shell-get-mode-name
                                              agent-shell--state)
                                             ""))
                             (cons :model (agent-shell-get-model-name
                                           agent-shell--state))))))
           (agent-shell--shell-buffer-rows :buffers buffers)))
         (actives (mapcar (lambda (row)
                            (or (agent-shell--format-relative-time
                                 (map-elt row :last-activity-time))
                                ""))
                          rows))
         (name-width (apply #'max
                            (mapcar (lambda (row)
                                      (length (map-elt row :name)))
                                    rows)))
         (status-width (apply #'max
                              (mapcar (lambda (row)
                                        (length (map-elt row :status)))
                                      rows)))
         (active-width (apply #'max (mapcar #'length actives)))
         (mode-width (apply #'max
                            (mapcar (lambda (row)
                                      (length (map-elt row :mode)))
                                    rows)))
         (model-width (apply #'max
                             (mapcar (lambda (row)
                                       (length (or (map-elt row :model) "")))
                                     rows)))
         (location-width (/ (window-width (minibuffer-window)) 3))
         (choices
          (seq-mapn
           (lambda (row active)
             (cons (propertize
                    (concat
                     (string-pad
                      (propertize (map-elt row :name)
                                  'face 'agent-shell-buffer-name)
                      (1+ name-width))
                     (string-pad
                      (propertize (map-elt row :status)
                                  'face (agent-shell--status-face
                                         (map-elt row :status)))
                      (1+ status-width))
                     (when (> active-width 0)
                       (concat
                        (propertize (string-pad active active-width nil t)
                                    'face 'agent-shell-session-date)
                        " "))
                     (string-pad
                      (propertize (map-elt row :mode)
                                  'face 'agent-shell-session-mode)
                      (1+ mode-width))
                     (when (> model-width 0)
                       (string-pad
                        (propertize (or (map-elt row :model) "")
                                    'face 'agent-shell-model)
                        (1+ model-width)))
                     (propertize (map-elt row :title)
                                 'face 'agent-shell-session-title)
                     " "
                     (let ((location
                            (agent-shell--truncate-location
                             :location (map-elt row :location)
                             :max-width location-width)))
                       (concat
                        (propertize " " 'display
                                    `(space :align-to
                                            (- right ,(1+ (string-width location)))))
                        (propertize location
                                    'face 'agent-shell-session-directory))))
                    'agent-shell--icon (map-elt row :icon))
                   (map-elt row :buffer)))
           rows actives)))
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
         :desc "New shell" "n" #'agent-shell-new-shell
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
