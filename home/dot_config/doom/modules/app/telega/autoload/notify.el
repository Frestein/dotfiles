;;; app/telega/autoload/notify.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;; INFO: Add space after vertical bar in folder prefix.

;;;###autoload
(defun fr/telega-folders-insert-personalized (&optional fmt-spec)
  "Frestein's inserter for the folders prefixing chat's title."
  (let ((fmt-spec (or fmt-spec (eval-when-compile
                                 (propertize "%F" 'face 'bold)))))
    (if telega-tdlib--folder-tags-enabled-p
        (telega-folders-insert-as-tags fmt-spec telega-chat-folders)
      (when (cond ((> (length telega-chat-folders) 1)
                   (telega-ins (telega-symbol 'multiple-folders)))
                  (telega-chat-folders
                   (telega-ins (telega-folder-format
                                fmt-spec (car telega-chat-folders)))))
        (telega-ins (concat (telega-symbol 'vertical-bar) " "))))))

;; INFO: Override default notification logic.
;; Many thanks - tychoish!
;; https://github.com/tychoish/.emacs.d/blob/bc32c80e53f0bc4ad7655871ee4672ff31693b77/lisp/tychoish-core.el#L1267

;;;###autoload
(defun fr/telega--chat-observable-p (msg)
  "Return non-nil if CHAT is observable."
  (let ((chat (telega-msg-chat msg)))
    (with-telega-chatbuf chat
      (and (telega-chatbuf--msg-observable-p msg)
           (not (telega-chatbuf--history-state-get :newer-freezed))))))

;;;###autoload
(defun fr/telega-notifications-msg-notify-p (msg)
  "Return non-nil if message MSG should pop-up notification."
  (let* ((chat (telega-msg-chat msg))
         (title (plist-get chat :title)))
    (cond
     ;; Chat window is open and viable: skip
     ((fr/telega--chat-observable-p msg)
      (progn (telega-debug "NOTIFY-CHECK: observed chat [%s], skip notify" title) nil))

     ;; If it's muted: skip
     ((telega-chat-muted-p chat)
      (progn (telega-debug "NOTIFY-CHECK: muted chat [%s], skip notify" title) nil))

     ;; For group chats where I am not a member: skip
     ((telega-chat-match-p chat '(and (type basicgroup supergroup channel) (not me-is-member)))
      (progn (telega-debug "NOTIFY-CHECK: group chat where I am not a member [%s], skip notify" title) nil))

     ;; Message I sent (from another device): skip
     ((telega-msg-match-p msg '(sender me))
      (progn (telega-debug "NOTIFY-CHECK: message I sent [%s], skip notify" title) nil))

     ;; Message that is a mention but notification of mentions are disabled: skip
     ((and (plist-get msg :contains_unread_mention)
           (telega-chat-notification-setting chat :disable_mention_notifications))
      (progn (telega-debug "NOTIFY-CHECK: contains a mention [%s], skip notify" title) nil))

     ;; For chats that are DM, secret or bots: notify
     ((telega-chat-match-p chat '(or (type private secret bot)))
      (progn (telega-debug "NOTIFY-CHECK: is DM or BOT [%s], can notify" title) t))

     ;; For groups where I am a member: notify
     ((telega-chat-match-p chat 'me-is-member)
      (progn (telega-debug "NOTIFY-CHECK: member of a group [%s], can notify" title) t))

     ;; Otherwise notify anyway with a warning message
     (t
      (progn (message (format "TELEGA-NOTIFY: unexpected message [%s], notifying anyway" title)) t)))))
