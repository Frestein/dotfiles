;;; tools/agent/autoload/notify.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(require 'subr-x)
(require 'json)

(declare-function agent-shell-shell-buffer "agent-shell")
(declare-function agent-shell-subscribe-to "agent-shell")
(declare-function agent-shell-unsubscribe "agent-shell")
(declare-function notifications-close-notification "notifications")
(declare-function notifications-notify "notifications")

(defvar-local fr/agent-shell--notification-subscriptions nil
  "Event subscriptions for desktop notifications in this shell.")

(defun fr/agent-shell--notifications-unsubscribe ()
  "Remove desktop notification subscriptions from the current shell."
  (when (fboundp 'agent-shell-unsubscribe)
    (dolist (subscription fr/agent-shell--notification-subscriptions)
      (ignore-errors
        (agent-shell-unsubscribe :subscription subscription))))
  (setq fr/agent-shell--notification-subscriptions nil))

(defun fr/agent-shell--window-shell-buffer (window)
  "Return the agent shell displayed by WINDOW, if any.

Both shell buffers and their viewport buffers count."
  (let ((buffer (window-buffer window)))
    (with-current-buffer buffer
      (cond
       ((derived-mode-p 'agent-shell-mode) buffer)
       ((and (derived-mode-p 'agent-shell-viewport-view-mode
                             'agent-shell-viewport-edit-mode)
             (fboundp 'agent-shell-shell-buffer))
        (ignore-errors
          (agent-shell-shell-buffer
           :viewport-buffer buffer
           :no-create t
           :no-error t)))))))

(defun fr/agent-shell--window-displays-session-p (window shell-buffer)
  "Return non-nil when WINDOW displays SHELL-BUFFER or its viewport."
  (eq (fr/agent-shell--window-shell-buffer window) shell-buffer))

(defun fr/agent-shell--session-window (shell-buffer &optional frame)
  "Return a window displaying SHELL-BUFFER or its viewport.

When FRAME is non-nil, search only that frame."
  (catch 'found
    (dolist (candidate (if frame (list frame) (frame-list)))
      (dolist (window (window-list candidate 'no-minibuf))
        (when (fr/agent-shell--window-displays-session-p window shell-buffer)
          (throw 'found window))))
    nil))

(defun fr/agent-shell--any-session-window (&optional frame)
  "Return a window displaying any agent shell or viewport.

When FRAME is non-nil, search only that frame."
  (catch 'found
    (dolist (candidate (if frame (list frame) (frame-list)))
      (dolist (window (window-list candidate 'no-minibuf))
        (when (fr/agent-shell--window-shell-buffer window)
          (throw 'found window))))
    nil))

(defun fr/agent-shell--reuse-window (shell-buffer)
  "Return an existing window to reuse for SHELL-BUFFER, or nil."
  (pcase fr/agent-shell-notification-reuse-window
    ('same-shell
     (fr/agent-shell--session-window shell-buffer))
    ('any-shell
     (or (fr/agent-shell--session-window shell-buffer)
         (fr/agent-shell--any-session-window)))
    (_ nil)))

(defun fr/agent-shell--visible-in-focused-frame-p (shell-buffer)
  "Return non-nil when SHELL-BUFFER is visible in a focused frame."
  (catch 'visible
    (dolist (frame (frame-list))
      (when (and (eq t (frame-focus-state frame))
                 (fr/agent-shell--session-window shell-buffer frame))
        (throw 'visible t)))
    nil))

(defun fr/agent-shell--hyprland-instance ()
  "Return the Hyprland instance serving the current Wayland display."
  (ignore-errors
    (let ((display (getenv "WAYLAND_DISPLAY"))
          current found)
      (when (and display (executable-find "hyprctl"))
        (with-temp-buffer
          (when (zerop (call-process "hyprctl" nil t nil "instances"))
            (dolist (line (split-string (buffer-string) "\n" t))
              (cond
               ((string-match "^instance \\([^:]+\\):" line)
                (setq current (match-string 1 line)))
               ((string-match "wl socket: \\(.*\\)$" line)
                (when (equal (match-string 1 line) display)
                  (setq found current)))))))
        found))))

(defun fr/agent-shell--hyprland-client-address (instance frame)
  "Return the Hyprland window address for FRAME on INSTANCE.

Return nil when no client matches FRAME's process and title."
  (let ((title (or (frame-parameter frame 'title)
                   (frame-parameter frame 'name)))
        (pid (emacs-pid))
        best)
    (when (and title (not (string-empty-p title)))
      (with-temp-buffer
        (when (zerop (call-process "hyprctl" nil t nil
                                   "--instance" instance
                                   "clients" "-j"))
          (goto-char (point-min))
          (let ((clients (ignore-errors
                           (json-parse-buffer
                            :object-type 'alist
                            :array-type 'list))))
            (dolist (client clients)
              (when (and (eql (alist-get 'pid client) pid)
                         (equal (alist-get 'title client) title))
                (let ((client-focus (or (alist-get 'focusHistoryID client) 0))
                      (best-focus (or (alist-get 'focusHistoryID best) 0)))
                  (when (or (null best) (< client-focus best-focus))
                    (setq best client)))))
            (alist-get 'address best)))))))

(defun fr/agent-shell--hyprland-focus-frame (frame)
  "Focus FRAME through Hyprland when running on PGTK/Wayland.

Return non-nil when Hyprland accepted the focus request."
  (when (and (eq window-system 'pgtk)
             (frame-live-p frame)
             (executable-find "hyprctl"))
    (let* ((instance (fr/agent-shell--hyprland-instance))
           (address (and instance
                         (fr/agent-shell--hyprland-client-address
                          instance frame))))
      (when (and address (string-match-p "^0x[0-9a-f]+$" address))
        (with-temp-buffer
          (when (zerop
                 (call-process
                  "hyprctl" nil t nil
                  "--instance" instance
                  "dispatch"
                  (format "hl.dsp.focus({ window = \"address:%s\" })"
                          address)))
            (string-match-p "\\`ok\\b" (string-trim (buffer-string)))))))))

;;;###autoload
(defcustom fr/agent-shell-notification-reuse-window 'any-shell
  "Which existing window to reuse after clicking a notification.
`same-shell' reuses only a window displaying the same shell or its
viewport.

`any-shell' prefers the same shell, but reuses a window displaying
any agent-shell session or its viewport.

Nil never reuses an existing window."
  :type '(choice (const :tag "Reuse the same shell" same-shell)
          (const :tag "Reuse any agent-shell window" any-shell)
          (const :tag "Do not reuse windows" nil))
  :group 'agent-shell)

;;;###autoload
(defcustom fr/agent-shell-notification-open-function 'pop-to-buffer
  "Function used to open a shell that is not already visible.
The function is called with one argument, the shell buffer after
clicking a notification.

A window is reused according to
`fr/agent-shell-notification-reuse-window'.  When no window is
reused, this function is called with the shell buffer.

When set to `pop-to-buffer' (the default), use `pop-to-buffer' when
no window is reused.

When set to `switch-to-buffer', use the selected window when no
window is reused.

Any other function is called with the shell buffer when no window is
reused."
  :type '(choice (const :tag "Pop to buffer when no window exists" pop-to-buffer)
          (const :tag "Use selected window when no window exists" switch-to-buffer)
          (function :tag "Custom display function"))
  :group 'agent-shell)

(defun fr/agent-shell--focus-frame (frame)
  "Focus FRAME through Hyprland when available, then through Emacs."
  (fr/agent-shell--hyprland-focus-frame frame)
  (select-frame-set-input-focus frame)
  (raise-frame frame))

(defun fr/agent-shell--focus-shell (shell-buffer)
  "Raise SHELL-BUFFER's frame and open it as configured."
  (when (buffer-live-p shell-buffer)
    (let* ((window (fr/agent-shell--reuse-window shell-buffer))
           (frame (if window
                      (window-frame window)
                    (selected-frame))))
      (fr/agent-shell--focus-frame frame)
      (cond
       ((null window)
        (funcall fr/agent-shell-notification-open-function shell-buffer))
       ((eq (fr/agent-shell--window-shell-buffer window) shell-buffer)
        (select-window window))
       ((window-dedicated-p window)
        (funcall fr/agent-shell-notification-open-function shell-buffer))
       (t
        (select-window window)
        (set-window-buffer window shell-buffer))))))

(defun fr/agent-shell--notification-body (shell-buffer text)
  "Build a notification body for SHELL-BUFFER.

Flatten TEXT to one line and truncate it to 240 characters."
  (let* ((text (format "%s" (or text "")))
         (text (string-trim
                (replace-regexp-in-string "[[:space:]]+" " " text))))
    (format "%s\n<span size=\"xx-small\"> </span>\n%s"
            (buffer-name shell-buffer)
            (if (> (length text) 240)
                (concat (substring text 0 237) "...")
              text))))

(defun fr/agent-shell--notify (shell-buffer title body urgency)
  "Show a desktop notification for SHELL-BUFFER.

TITLE is the state shown after the \"agent-shell — \" prefix.  BODY and
URGENCY are passed to `notifications-notify'.  The notification is
suppressed when the shell is visible in a focused frame.  Clicking it
raises the shell."
  (when (and (buffer-live-p shell-buffer)
             (not (fr/agent-shell--visible-in-focused-frame-p shell-buffer)))
    (with-demoted-errors "agent-shell notifications: %s"
      (require 'notifications)
      (notifications-notify
       :app-name "agent-shell"
       :title (format "agent-shell — %s" title)
       :body (fr/agent-shell--notification-body shell-buffer body)
       :urgency urgency
       :actions '("default" "Open session")
       :on-action (lambda (id _action)
                    (ignore-errors
                      (notifications-close-notification id))
                    (fr/agent-shell--focus-shell shell-buffer))))))

(defun fr/agent-shell--on-permission-request (shell-buffer event)
  "Notify about a permission request EVENT for SHELL-BUFFER."
  (let* ((data (alist-get :data event))
         (tool-call (alist-get :tool-call data))
         (summary (or (alist-get :title tool-call)
                      (alist-get :kind tool-call)
                      "The agent is waiting for permission.")))
    (fr/agent-shell--notify shell-buffer "Permission required" summary 'critical)))

(defun fr/agent-shell--on-elicitation-request (shell-buffer event)
  "Notify about an elicitation EVENT for SHELL-BUFFER."
  (let* ((data (alist-get :data event))
         (message (alist-get :message data)))
    (fr/agent-shell--notify
     shell-buffer "Input required"
     (or message "The agent is waiting for an answer.")
     'critical)))

(defun fr/agent-shell--on-turn-complete (shell-buffer event)
  "Notify about a turn-complete EVENT for SHELL-BUFFER."
  (let ((reason (alist-get :stop-reason (alist-get :data event))))
    (pcase reason
      ("end_turn"
       (fr/agent-shell--notify shell-buffer "Finished" "Turn completed." 'normal))
      ("cancelled"
       (fr/agent-shell--notify shell-buffer "Interrupted" "Turn cancelled." 'normal))
      ("max_tokens"
       (fr/agent-shell--notify
        shell-buffer "Stopped" "Maximum token limit reached." 'critical))
      ("max_turn_requests"
       (fr/agent-shell--notify
        shell-buffer "Stopped" "Maximum request limit reached." 'critical))
      ("refusal"
       (fr/agent-shell--notify
        shell-buffer "Refused" "The agent refused to continue." 'critical))
      (_
       (fr/agent-shell--notify
        shell-buffer "Stopped"
        (if reason
            (format "Stop reason: %s" reason)
          "The turn ended without a stop reason.")
        'normal)))))

(defun fr/agent-shell--on-error (shell-buffer event)
  "Notify about a failed ACP request EVENT for SHELL-BUFFER."
  (let* ((data (alist-get :data event))
         (message (alist-get :message data))
         (code (alist-get :code data)))
    (fr/agent-shell--notify
     shell-buffer "Error"
     (cond
      (message message)
      (code (format "ACP request failed with code %s." code))
      (t "ACP request failed."))
     'critical)))

;;;###autoload
(defun fr/agent-shell--notifications-setup ()
  "Subscribe the current agent-shell buffer to desktop notifications."
  (fr/agent-shell--notifications-unsubscribe)
  (let ((shell-buffer (current-buffer))
        subscriptions)
    (dolist (spec '((permission-request . fr/agent-shell--on-permission-request)
                    (elicitation-request . fr/agent-shell--on-elicitation-request)
                    (turn-complete . fr/agent-shell--on-turn-complete)
                    (error . fr/agent-shell--on-error)))
      (let ((event (car spec))
            (handler (cdr spec)))
        (push (agent-shell-subscribe-to
               :shell-buffer shell-buffer
               :event event
               :on-event (lambda (event)
                           (funcall handler shell-buffer event)))
              subscriptions)))
    (setq fr/agent-shell--notification-subscriptions
          (nreverse subscriptions))))
