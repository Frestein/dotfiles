;;; tools/daemons/autoload/consult.el -*- lexical-binding: t; -*-
;;;###if (modulep! :completion vertico)

;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;;; Commentary:
;; A Consult picker for daemons. Annotations show the unit-file state and
;; the unit description in columns, the preview shows the colored status
;; output, and Embark actions manage the selected service without leaving
;; the picker.

;;; Code:

(require 'ansi-color)
(require 'consult)
(require 'daemons)
(require 'subr-x)

(defcustom fr/daemons-consult-follow-interval 1
  "Seconds between status preview refreshes in the daemons picker."
  :type 'number
  :group 'daemons)

(defvar fr/daemons-consult--history nil
  "History for daemon selection.")

(defvar fr/daemons-consult--status-cache nil
  "Unit-file statuses of the active daemons Consult session.")

(defvar fr/daemons-consult--description-process nil
  "Process fetching systemd unit descriptions.")

(defvar fr/daemons-consult--current nil
  "Daemon whose status is shown in the preview.")

(defvar fr/daemons-consult--follow-timer nil
  "Timer refreshing the daemon preview.")

(defmacro fr/daemons-consult--define-action (name command docstring)
  "Define an Embark action NAME that runs daemons COMMAND.
DOCSTRING is the docstring of the defined command."
  `(defun ,name (daemon)
     ,docstring
     (interactive (list (daemons--completing-read)))
     (fr/daemons-consult--run (quote ,command) daemon)))

(defun fr/daemons-consult--column (string column face)
  "Return STRING in FACE aligned at COLUMN."
  (concat " "
          (propertize " " 'display `(space :align-to ,column))
          (propertize string 'face face)))

(defun fr/daemons-consult--status-face (status)
  "Return the daemons face for unit-file STATUS."
  (cond ((not (and (boundp 'daemons-systemd-color) daemons-systemd-color))
         'completions-annotations)
        ((member status '("enabled" "enabled-runtime"))
         'daemons-systemd-enabled)
        ((string= status "disabled") 'daemons-systemd-disabled)
        ((member status '("alias" "linked" "linked-runtime"))
         'daemons-systemd-alias)
        ((member status '("masked" "masked-runtime"))
         'daemons-systemd-masked)
        ((string= status "static") 'daemons-systemd-static)
        ((string= status "generated") 'daemons-systemd-generated)
        ((string= status "indirect") 'daemons-systemd-indirect)
        ((string= status "transient") 'daemons-systemd-transient)
        ((string= status "bad") 'daemons-systemd-bad)
        (t 'completions-annotations)))

(defun fr/daemons-consult--annotation (candidate statuses descriptions)
  "Return the annotation for CANDIDATE.
STATUSES maps daemon names to unit-file states and DESCRIPTIONS
maps unit names to descriptions."
  (let* ((width (window-width (minibuffer-window)))
         (status-column (min 40 (max 20 (- width 30))))
         (description-column (+ status-column 12))
         (status (gethash candidate statuses))
         (unit (and (fboundp 'daemons-systemd--unit-name)
                    (daemons-systemd--unit-name candidate)))
         (description (and unit (gethash unit descriptions))))
    (concat
     (when (and status (not (string-empty-p status)))
       (fr/daemons-consult--column
        status status-column (fr/daemons-consult--status-face status)))
     (when (and description (not (string-empty-p description)))
       (fr/daemons-consult--column
        (truncate-string-to-width
         description (max 10 (- width description-column 2)) nil nil "…")
        description-column 'completions-annotations)))))

(defun fr/daemons-consult--parse-descriptions (output descriptions)
  "Add unit descriptions from OUTPUT to DESCRIPTIONS."
  (dolist (block (split-string output "\n\n" t))
    (let ((id nil)
          (description nil))
      (dolist (line (split-string block "\n" t))
        (cond ((string-prefix-p "Id=" line)
               (setq id (substring line 3)))
              ((string-prefix-p "Description=" line)
               (setq description (substring line 12)))))
      (when (and id description)
        (puthash id description descriptions)))))

(defun fr/daemons-consult--fetch-descriptions (daemons descriptions)
  "Fetch descriptions of DAEMONS into DESCRIPTIONS asynchronously.
DAEMONS are names without their unit type and DESCRIPTIONS is a
hash table keyed by systemd unit names."
  (when (and daemons
             (eq (daemons-init-system-submodule) 'daemons-systemd))
    (when (and fr/daemons-consult--description-process
               (process-live-p fr/daemons-consult--description-process))
      (delete-process fr/daemons-consult--description-process))
    (let ((buffer (get-buffer-create " *daemons-consult-descriptions*")))
      (with-current-buffer buffer
        (erase-buffer))
      (setq fr/daemons-consult--description-process
            (make-process
             :name "daemons-descriptions"
             :buffer buffer
             :command (append (split-string (daemons-systemd--cmd) " ")
                              (list "show" "-p" "Id,Description" "--no-pager")
                              (mapcar #'daemons-systemd--unit-name daemons))
             :noquery t
             :sentinel
             (lambda (process _event)
               (when (eq (process-status process) 'exit)
                 (when-let ((process-buffer (process-buffer process)))
                   (fr/daemons-consult--parse-descriptions
                    (with-current-buffer process-buffer
                      (buffer-string))
                    descriptions))
                 (run-at-time
                  0 nil
                  (lambda ()
                    (when-let* ((window (active-minibuffer-window))
                                ((fboundp 'vertico--exhibit))
                                ((string-prefix-p
                                  "Daemon"
                                  (with-selected-window window
                                    (substring-no-properties
                                     (minibuffer-prompt))))))
                      (with-selected-window window
                        (vertico--exhibit))))))))))))

(defun fr/daemons-consult--colorize-ansi (string)
  "Return STRING with its ANSI color codes applied as faces."
  (let ((result (ansi-color-apply string))
        (position 0))
    (while (< position (length result))
      (let* ((value (get-text-property position 'font-lock-face result))
             (next (next-single-property-change position 'font-lock-face result)))
        (when value
          (add-text-properties position (or next (length result))
                               (list 'face value 'font-lock-face value)
                               result))
        (setq position (or next (length result)))))
    result))

(defun fr/daemons-consult--preview (daemon buffer)
  "Insert the status output of DAEMON into BUFFER."
  (with-current-buffer buffer
    (let ((inhibit-read-only t)
          (inhibit-message t))
      (erase-buffer)
      (daemons--run 'status daemon)
      (let ((colored (fr/daemons-consult--colorize-ansi (buffer-string))))
        (erase-buffer)
        (insert colored))
      (unless (eq major-mode 'special-mode)
        (special-mode))
      (goto-char (point-min)))))

(defun fr/daemons-consult--follow ()
  "Refresh the status preview of the current daemon."
  (when (and fr/daemons-consult--current
             (not (string-empty-p fr/daemons-consult--current)))
    (fr/daemons-consult--preview
     fr/daemons-consult--current
     (get-buffer-create " *daemons-consult-preview*"))))

(defun fr/daemons-consult--start-follow ()
  "Start refreshing the daemon preview periodically."
  (fr/daemons-consult--stop-follow)
  (setq fr/daemons-consult--follow-timer
        (run-at-time fr/daemons-consult-follow-interval
                     fr/daemons-consult-follow-interval
                     #'fr/daemons-consult--follow)))

(defun fr/daemons-consult--stop-follow ()
  "Stop refreshing the daemon preview."
  (when (timerp fr/daemons-consult--follow-timer)
    (cancel-timer fr/daemons-consult--follow-timer))
  (setq fr/daemons-consult--follow-timer nil
        fr/daemons-consult--current nil))

(defun fr/daemons-consult--state ()
  "Return a Consult state function that previews daemon status."
  (let ((preview (consult--buffer-preview))
        (buffer (get-buffer-create " *daemons-consult-preview*")))
    (lambda (action candidate)
      (pcase action
        ('setup (fr/daemons-consult--start-follow))
        ('preview (setq fr/daemons-consult--current candidate))
        ('exit (fr/daemons-consult--stop-follow)
               (setq fr/daemons-consult--status-cache nil)))
      (funcall preview action
               (and candidate
                    (eq action 'preview)
                    (progn
                      (fr/daemons-consult--preview candidate buffer)
                      buffer))))))

(defun fr/daemons-consult--prompt ()
  "Return the minibuffer prompt for the current daemon scope."
  (if (eq (daemons-init-system-submodule) 'daemons-systemd)
      (format "Daemon (%s): " (if daemons-systemd-is-user "user" "system"))
    "Daemon: "))

(defun fr/daemons-consult--read ()
  "Read a daemon name with Consult."
  (let* ((entries (daemons--list (daemons-init-system-submodule)))
         (candidates (mapcar #'car entries))
         (statuses (make-hash-table :test #'equal))
         (descriptions (make-hash-table :test #'equal)))
    (dolist (entry entries)
      (let ((columns (cadr entry)))
        (puthash (car entry)
                 (if (and (vectorp columns) (> (length columns) 1))
                     (substring-no-properties (aref columns 1))
                   "")
                 statuses)))
    (setq fr/daemons-consult--status-cache statuses)
    (fr/daemons-consult--fetch-descriptions candidates descriptions)
    (unwind-protect
        (minibuffer-with-setup-hook
            (lambda ()
              ;; Set this even before Embark loads: the first `embark-act'
              ;; would otherwise quit the picker. The journal and status
              ;; actions leave it, since they open their own buffers.
              (setq-local embark-quit-after-action
                          '((fr/daemons-consult-journal . t)
                            (fr/daemons-consult-status . t)
                            (fr/daemons-consult-status-follow . t)
                            (t . nil))))
          (consult--read
           candidates
           :prompt (fr/daemons-consult--prompt)
           :sort nil
           :preview-key 'any
           :category 'fr/daemons-service
           :history 'fr/daemons-consult--history
           :annotate (lambda (candidate)
                       (fr/daemons-consult--annotation
                        candidate statuses descriptions))
           :state (fr/daemons-consult--state)))
      (fr/daemons-consult--stop-follow))))

(defun fr/daemons-consult--refresh-status (daemon)
  "Refresh the cached unit-file status of DAEMON."
  (when (and fr/daemons-consult--status-cache
             (eq (daemons-init-system-submodule) 'daemons-systemd))
    (let ((status (string-trim
                   (daemons--shell-command-to-string
                    (format "%s is-enabled %s 2>/dev/null"
                            (daemons-systemd--cmd)
                            (daemons-systemd--unit-name daemon))))))
      (unless (string-empty-p status)
        (puthash daemon status fr/daemons-consult--status-cache)))))

(defun fr/daemons-consult--refresh (daemon)
  "Refresh the picker after acting on DAEMON."
  (setq fr/daemons-consult--current daemon)
  (fr/daemons-consult--refresh-status daemon)
  (when-let ((buffer (get-buffer " *daemons-consult-preview*")))
    (fr/daemons-consult--preview daemon buffer))
  (when (and (minibufferp) (fboundp 'vertico--exhibit))
    (vertico--exhibit)))

(defun fr/daemons-consult--run (command daemon)
  "Run daemons COMMAND on DAEMON."
  (unless (and daemon (not (string-empty-p daemon)))
    (user-error "No daemon selected"))
  (let ((buffer (get-buffer-create " *daemons-consult-output*"))
        (command-fun (daemons--command command (daemons-init-system-submodule))))
    (unless command-fun
      (user-error "No daemon command: %s" command))
    (with-current-buffer buffer
      (let ((inhibit-read-only t))
        (erase-buffer)))
    (let ((code (process-file-shell-command
                 (concat (funcall command-fun daemon) " 2>&1")
                 nil buffer)))
      (if (and (integerp code) (zerop code))
          (fr/daemons-consult--refresh daemon)
        (display-buffer buffer)
        (message "Command `%s' failed for %s" command daemon)))))

(defun fr/daemons-consult--fill-status (daemon)
  "Replace the current buffer contents with the colored status of DAEMON."
  (let ((inhibit-read-only t)
        (hostname (daemons--get-user-and-hostname default-directory)))
    (erase-buffer)
    (daemons--run 'status daemon)
    (let ((raw (buffer-string)))
      (erase-buffer)
      (daemons--insert-header
       (format "Output of `status` on `%s` (%s):" daemon hostname))
      (insert (fr/daemons-consult--colorize-ansi raw)))))

(defun fr/daemons-consult--show-status (daemon)
  "Show the status of DAEMON in the daemons output buffer."
  (let* ((hostname (daemons--get-user-and-hostname default-directory))
         (buffer (get-buffer-create (daemons--get-output-buffer-name hostname))))
    (with-current-buffer buffer
      (setq buffer-read-only nil
            daemons--current-id daemon)
      (when daemons-always-sudo
        (daemons--sudo))
      (fr/daemons-consult--fill-status daemon)
      (daemons-output-mode))
    (if daemons-show-output-in-minibuffer
        (message "%s" (with-current-buffer buffer (buffer-string)))
      (switch-to-buffer-other-window buffer))))

(defvar fr/daemons-consult--status-buffer nil
  "Daemons output buffer refreshed by the follow action.")

(defvar fr/daemons-consult--status-timer nil
  "Timer refreshing the daemons output buffer.")

(defun fr/daemons-consult--refresh-status-buffer ()
  "Refresh the followed daemons output buffer."
  (if (and fr/daemons-consult--status-buffer
           (buffer-live-p fr/daemons-consult--status-buffer)
           (get-buffer-window fr/daemons-consult--status-buffer t))
      (with-current-buffer fr/daemons-consult--status-buffer
        (when daemons--current-id
          (fr/daemons-consult--fill-status daemons--current-id)))
    (fr/daemons-consult--stop-status-follow)))

(defun fr/daemons-consult--start-status-follow (buffer)
  "Refresh the daemons output BUFFER periodically."
  (fr/daemons-consult--stop-status-follow)
  (setq fr/daemons-consult--status-buffer buffer
        fr/daemons-consult--status-timer
        (run-at-time fr/daemons-consult-follow-interval
                     fr/daemons-consult-follow-interval
                     #'fr/daemons-consult--refresh-status-buffer)))

(defun fr/daemons-consult--stop-status-follow ()
  "Stop refreshing the daemons output buffer."
  (when (timerp fr/daemons-consult--status-timer)
    (cancel-timer fr/daemons-consult--status-timer))
  (setq fr/daemons-consult--status-timer nil
        fr/daemons-consult--status-buffer nil))

;;;###autoload
(defun fr/daemons-consult-toggle-follow ()
  "Toggle periodic refresh of the current daemons output buffer."
  (interactive)
  (if (and fr/daemons-consult--status-timer
           (eq (current-buffer) fr/daemons-consult--status-buffer))
      (progn
        (fr/daemons-consult--stop-status-follow)
        (message "Follow stopped"))
    (unless daemons--current-id
      (user-error "No daemon in this buffer"))
    (fr/daemons-consult--start-status-follow (current-buffer))
    (message "Following %s" daemons--current-id)))

;;;###autoload
(defun fr/daemons-consult ()
  "Select a daemon with Consult and show its status."
  (interactive)
  (require 'daemons)
  (let ((daemon (fr/daemons-consult--read)))
    (when daemon
      (fr/daemons-consult--show-status daemon))))

(defun fr/daemons-consult-status (daemon)
  "Show the status of the selected DAEMON."
  (interactive (list (daemons--completing-read)))
  (fr/daemons-consult--show-status daemon))

(defun fr/daemons-consult-status-follow (daemon)
  "Show the status of the selected DAEMON and keep refreshing it."
  (interactive (list (daemons--completing-read)))
  (let ((hostname (daemons--get-user-and-hostname default-directory)))
    (fr/daemons-consult--show-status daemon)
    (fr/daemons-consult--start-status-follow
     (get-buffer (daemons--get-output-buffer-name hostname)))))

(fr/daemons-consult--define-action fr/daemons-consult-start start
  "Start the selected DAEMON.")

(fr/daemons-consult--define-action fr/daemons-consult-stop stop
  "Stop the selected DAEMON.")

(fr/daemons-consult--define-action fr/daemons-consult-restart restart
  "Restart the selected DAEMON.")

(fr/daemons-consult--define-action fr/daemons-consult-reload reload
  "Reload the selected DAEMON.")

(fr/daemons-consult--define-action fr/daemons-consult-enable enable
  "Enable the selected DAEMON.")

(fr/daemons-consult--define-action fr/daemons-consult-disable disable
  "Disable the selected DAEMON.")

(when (modulep! +journalctl)
  (defun fr/daemons-consult-journal (daemon)
    "Open the journal for the selected DAEMON."
    (interactive (list (daemons--completing-read)))
    (fr/daemons-journalctl-open
     (daemons-systemd--unit-name daemon)
     (bound-and-true-p daemons-systemd-is-user))))

(defvar fr/daemons-consult-action-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "RET") #'fr/daemons-consult-status)
    (define-key map (kbd "S-<return>") #'fr/daemons-consult-status-follow)
    (define-key map (kbd "s") #'fr/daemons-consult-start)
    (define-key map (kbd "S") #'fr/daemons-consult-stop)
    (define-key map (kbd "R") #'fr/daemons-consult-restart)
    (define-key map (kbd "r") #'fr/daemons-consult-reload)
    (define-key map (kbd "e") #'fr/daemons-consult-enable)
    (define-key map (kbd "d") #'fr/daemons-consult-disable)
    (when (fboundp 'fr/daemons-consult-journal)
      (define-key map (kbd "j") #'fr/daemons-consult-journal))
    map)
  "Embark action map for daemon candidates.")
