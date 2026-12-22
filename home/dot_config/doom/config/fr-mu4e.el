;;; config/fr-mu4e.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Generated from config.org - do not edit directly.

(when (modulep! :email mu4e)
  ;; Advice must exist before Doom's `after! mu4e' calls the function.
  (defadvice! fr/mu4e-initialise-icons-a (&rest _)
    :after #'+mu4e-initialise-icons
    (setopt mu4e-use-fancy-chars t)
    (setq mu4e-modeline-all-clear     (cons "C:" (+mu4e-normalised-icon "nf-md-email_off" :set "mdicon" :height 1.0 :space-right t))   ; 󱏣
          mu4e-modeline-all-read      (cons "R:" (+mu4e-normalised-icon "nf-md-email_check" :set "mdicon" :height 1.0 :space-right t)) ; 󰪱
          mu4e-modeline-new-items     (cons "N:" (+mu4e-normalised-icon "nf-md-email_sync" :set "mdicon" :height 1.0 :space-right t))  ; 󱋇
          mu4e-modeline-unread-items  (cons "U:" (+mu4e-normalised-icon "nf-md-email_alert" :set "mdicon" :height 1.0 :space-right t)) ; 󰛏
          mu4e-headers-attach-mark    (cons "a"  (+mu4e-normalised-icon "nf-md-attachment" :set "mdicon" :color "silver"))             ; 󰁦
          mu4e-headers-calendar-mark  (cons "c"  (+mu4e-normalised-icon "nf-cod-calendar" :set "codicon"))                             ; 
          mu4e-headers-draft-mark     (cons "d"  (+mu4e-normalised-icon "nf-fa-pencil"))                                               ; 
          mu4e-headers-encrypted-mark (cons "e"  (+mu4e-normalised-icon "nf-cod-lock" :set "codicon"))                                 ; 
          mu4e-headers-flagged-mark   (cons "F"  (+mu4e-normalised-icon "nf-md-flag_outline" :set "mdicon"))                           ; 󰈽
          mu4e-headers-list-mark      (cons "l"  (+mu4e-normalised-icon "nf-fa-list"))                                                 ; 
          mu4e-headers-new-mark       (cons "n"  (+mu4e-normalised-icon "nf-md-new_box" :set "mdicon" :height 0.95))                   ; 󰎔
          mu4e-headers-passed-mark    (cons "P"  (+mu4e-normalised-icon "nf-oct-arrow_right" :set "octicon"))                          ; 
          mu4e-headers-personal-mark  (cons "p"  (+mu4e-normalised-icon "nf-fa-user_o"))                                               ; 
          mu4e-headers-replied-mark   (cons "r"  (+mu4e-normalised-icon "nf-fa-reply"))                                                ; 
          mu4e-headers-seen-mark      (cons "s"  "")
          mu4e-headers-signed-mark    (cons "S"  (+mu4e-normalised-icon "nf-md-shield_outline" :set "mdicon"))                         ; 󰒙
          mu4e-headers-trashed-mark   (cons "t"  (+mu4e-normalised-icon "nf-fa-trash_o"))                                              ; 
          mu4e-headers-unread-mark    (cons "u"  (+mu4e-normalised-icon "nf-fa-eye_slash" :v-adjust 0.05))))                           ; 

  (after! mu4e
    (setopt mu4e-attachment-dir "~/Downloads/mu4e")
    (setopt mu4e-update-interval 300)
    (setopt mu4e-notification-support nil)
    (setopt mu4e-main-hide-personal-addresses t)
    (setopt sendmail-program (executable-find "msmtp"))
    (setopt message-send-mail-function #'message-send-mail-with-sendmail)
    (setopt message-sendmail-f-is-evil t)
    (setopt send-mail-function #'sendmail-send-it)
    (setopt doom-modeline-mu4e t)

    (setopt mu4e-bookmarks
            '((:name "Unread messages"
               :query "maildir:/gmail/inbox AND (flag:new OR flag:unread)"
               :favorite t
               :hide-if-no-unread t
               :key ?u)
              (:name "Today's messages"
               :query "date:today..now"
               :key ?t)
              (:name "Last 7 days"
               :query "date:7d..now"
               :hide-unread t
               :key ?w)
              (:name "Messages with images"
               :query "mime:image/*"
               :key ?p)))

    (when (modulep! :email mu4e +gmail)
      ;; don't need to run cleanup after indexing for gmail
      (setopt mu4e-index-cleanup nil)
      ;; because gmail uses labels as folders we can use lazy check since
      ;; messages don't really "move"
      (setopt mu4e-index-lazy-check t))

    (when (modulep! :email mu4e +org)
      (setq +mu4e-compose-org-msg-toggle-next nil))

    (map! :map mu4e-main-mode-map
          :n "q" (lambda () (interactive) (mu4e-quit t))
          :n "Q" #'mu4e-quit))

  (set-email-account! "fresteinart@gmail.com"
                      '((mu4e-sent-folder       . "/gmail/sent")
                        (mu4e-drafts-folder     . "/gmail/drafts")
                        (mu4e-trash-folder      . "/gmail/trash")
                        (mu4e-refile-folder     . "/gmail/all")
                        (mu4e-maildir-shortcuts . (("/gmail/inbox" . ?i)
                                                   ("/gmail/important" . ?I)
                                                   ("/gmail/starred" . ?s)
                                                   ("/gmail/sent" . ?S)
                                                   ("/gmail/drafts" . ?d)
                                                   ("/gmail/all" . ?a)
                                                   ("/gmail/spam" . ?t)
                                                   ("/gmail/trash" . ?T)))
                        (smtpmail-smtp-user     . "fresteinart@gmail.com")
                        (user-mail-address      . "fresteinart@gmail.com")
                        (mu4e-compose-signature . "Frestein"))
                      t)

  (defun mu4e-process-running-p ()
    "Check if mu process is running."
    (not (string-equal (shell-command-to-string "pgrep -x mu") "")))

  (unless (mu4e-process-running-p)
    (if (daemonp)
        (add-hook! doom-first-input
          (let ((current (current-buffer)))
            (mu4e 'no-popup)
            (switch-to-buffer current)))
      (add-hook! doom-init-ui (mu4e 'no-popup)))))
