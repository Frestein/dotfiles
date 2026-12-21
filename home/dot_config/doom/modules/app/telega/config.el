;;; app/telega/config.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

(defun fr/telega-disable-smartparens-h ()
  "Disable smartparens in Telega chat buffers when it is active."
  (when (bound-and-true-p smartparens-mode)
    (smartparens-mode -1)))

(use-package! telega
  :hook ((telega-load . telega-appindicator-mode)
         (telega-load . telega-mode-line-mode)
         (telega-load . telega-autoplay-mode)
         (telega-chat-mode . fr/telega-disable-smartparens-h)
         (telega-chat-mode . telega-completions-setup-capf)
         (telega-root-mode . doom-disable-show-paren-mode-h)
         (telega-chat-mode . doom-disable-show-paren-mode-h))
  :init
  (setopt telega-directory    (concat (getenv "XDG_DATA_HOME")  "/telega")
          telega-database-dir (concat (getenv "XDG_DATA_HOME")  "/telega/db")
          telega-cache-dir    (concat (getenv "XDG_CACHE_HOME") "/telega/cache")
          telega-temp-dir     (concat (getenv "XDG_CACHE_HOME") "/telega/temp"))
  :config
  (setopt telega-server-libs-prefix "/usr")
  (setopt telega-msg-save-dir (concat (xdg-user-dir "DOWNLOAD") "/telega"))
  (setopt telega-root-default-view-function 'telega-view-folders)
  (setopt telega-translate-to-language-by-default "ru")
  (setopt telega-chat-show-deleted-messages-for '(not saved-messages))
  (setopt telega-chat-input-markups '("org" "markdown2"))
  (setopt telega-sticker-size '(8 . 26))
  (setopt telega-use-images t)
  (setopt telega-animation-play-inline 60)

  ;; Keep unread counters, but hide mentions from the global mode line.
  (setopt telega-mode-line-string-format
          (remove '(:eval (telega-mode-line-mentions 'messages))
                  telega-mode-line-string-format))
  (telega-mode-line-update)

  (setopt telega-video-player-command (cond ((executable-find "mpv")
                                             '(concat "mpv"
                                               (when telega-ffplay-media-timestamp
                                                 (format " --start=%f" telega-ffplay-media-timestamp))
                                               (when telega-video-play-incrementally
                                                 " --cache=no")))
                                            ((executable-find "ffplay")
                                             '(concat "ffplay -autoexit"
                                               (when telega-ffplay-media-timestamp
                                                 (format " -ss %f" telega-ffplay-media-timestamp))))))

  (when (executable-find "tgs2png")
    (setopt telega-sticker-animated-play t))

  (setopt telega-known-inline-bots (append telega-known-inline-bots
                                           '("@vid" "@wiki" "@foursquare")))

  (setopt telega-filter-button-width '(0.10 10 20))

  (setopt telega-filters-custom '(("Main" . main)
                                  ("lng_filters_type_no_archived" . archive)))

  (setopt telega-date-format-alist '((today          . "%I:%M %p ")
                                     (this-week      . "%I:%M %p ")
                                     (old            . "%d.%m.%y ")
                                     (date           . "%d.%m.%y")
                                     (time           . "%I:%M %p")
                                     (date-time      . "%d.%m.%y %a %I:%M %p")
                                     (date-long      . "%d %B %Y")
                                     (date-break-bar . "%d %B %Y %a")))

  ;; TODO: Use 'setopt' after issue will be closed.
  ;; https://github.com/zevlg/telega.el/issues/547
  (setq telega-builtin-palettes-alist
        `((light
           ((:outline "#cc241d") (:foreground "#bb3e06")     (:background ,(doom-color 'bg)))
           ((:outline "#d65d0e") (:foreground "DarkOrange3") (:background ,(doom-color 'bg)))
           ((:outline "#897ea6") (:foreground "purple3")     (:background ,(doom-color 'bg)))
           ((:outline "#98971a") (:foreground "#98971a")     (:background ,(doom-color 'bg)))
           ((:outline "#689d6a") (:foreground "cyan4")       (:background ,(doom-color 'bg)))
           ((:outline "#458588") (:foreground "#458588")     (:background ,(doom-color 'bg)))
           ((:outline "#b16286") (:foreground "DeepPink3")   (:background ,(doom-color 'bg))))
          (dark
           ((:outline "#fb4934") (:foreground "#cc241d")     (:background ,(doom-color 'bg)))
           ((:outline "#fe8019") (:foreground "DarkOrange2") (:background ,(doom-color 'bg)))
           ((:outline "#d3869b") (:foreground "violet")      (:background ,(doom-color 'bg)))
           ((:outline "#b8bb26") (:foreground "#b8bb26")     (:background ,(doom-color 'bg)))
           ((:outline "#8ec07c") (:foreground "cyan3")       (:background ,(doom-color 'bg)))
           ((:outline "#83a598") (:foreground "#83a598")     (:background ,(doom-color 'bg)))
           ((:outline "#d3869b") (:foreground "#d3869b")     (:background ,(doom-color 'bg))))))

  (custom-set-faces!
    `(telega-msg-heading :background ,(doom-color 'base3) :extend t)
    '(telega-entity-type-code :inherit font-lock-number-face))

  (setopt telega-chat-header-line-format
          '((:eval (telega-chatbuf-header-concat
                    " " (telega-chatbuf-header-msg-filter)))
            (:eval (telega-chatbuf-header-concat
                    " " (telega-chatbuf-header-preview-mode)))
            (:eval (telega-chatbuf-header-concat
                    " " (telega-chatbuf-header-highlight-text)))
            (:eval (telega-mode-line-align
                    'center
                    (telega-chatbuf-header-concat
                     " " (telega-chatbuf-header-messages-count))
                    telega-chat-fill-column))
            (:eval (telega-mode-line-align
                    'right
                    (telega-chatbuf-header-concat
                     " " (telega-chatbuf-header-topic 30))
                    telega-chat-fill-column))))

  (when (modulep! +icons)
    (fr/telega--setup-icons))

  ;; Adapted from telega.el@d1682e1.
  ;; INFO: Redesign, make topic icon optional.
  (defadvice! fr/telega-chatbuf-prompt-ins-topic (&optional max-width with-topic-icon-p)
    "Inserter for the current topic in the chatbuf's input prompt."
    :override #'telega-chatbuf-prompt-ins-topic
    (telega-chatbuf--dirtiness-init "topic")

    (when (telega-topic-match-p telega-chatbuf--topic
            '(type forum sm dm))
      (telega-ins--with-attrs (list :max max-width :align 'left :elide t
                                    :face 'telega-shadow)
        (telega-ins (telega-symbol 'topic))
        (telega-ins--topic-title telega-chatbuf--topic
          :with-icon-p with-topic-icon-p
          :with-maybe-pin-p t))))

  ;; INFO: Redesign, make topic icon optional.
  (defadvice! fr/telega-chatbuf-header-topic (&optional max-width with-topic-icon-p)
    "Formatter for the chatbuf's topic or messages thread."
    :override #'telega-chatbuf-header-topic
    (telega-chatbuf--dirtiness-init "topic")

    (when telega-chatbuf--topic
      (telega-ins--as-string
       (telega-ins--with-attrs (list :max (or max-width 40) :align 'left :elide t)
         (if (telega-topic-match-p telega-chatbuf--topic '(type thread))
             (progn
               (telega-ins--with-face 'telega-shadow
                 (telega-ins (telega-symbol 'reply)))
               (telega-ins--content-one-line (telega-chatbuf--topic-thread-msg)))
           (telega-ins (telega-symbol 'topic))
           (telega-ins--topic-title telega-chatbuf--topic
             :with-icon-p with-topic-icon-p
             :with-maybe-pin-p t))))))

  ;; Adapted from telega.el@d1682e1.
  ;; INFO: Redesign topic.
  (defadvice! fr/telega-ins--message-header (msg &optional msg-chat msg-sender
                                                 addon-inserter)
    "Insert message's MSG header, everything except for message content.
MSG-CHAT - Chat for which to insert message header.
MSG-SENDER - Sender of the message.
If ADDON-INSERTER function is specified, it is called with one
argument - MSG to insert additional information after header."
    :override #'telega-ins--message-header
    (let* ((date-and-status
            (when (eq telega-msg-heading-trail 'date-and-status)
              (telega-ins--as-string
               (telega-ins--message-date-and-status msg))))
           (dwidth (- telega-chat-fill-column
                      (if (stringp date-and-status)
                          (string-width date-and-status)
                        0)))
           (chat (or msg-chat (telega-msg-chat msg)))
           (sender (or msg-sender (telega-msg-sender msg)))
           (telega-palette-context 'msg-header)
           (palette (telega-msg-sender-palette sender)))
      (cl-assert sender)
      (telega-ins--with-props
          (list 'action (lambda (button)
                          ;; NOTE: check for custom message :action first
                          ;; - [RESEND] button uses :action
                          ;; - via @bot link uses :action
                          (or (telega-button--action button)
                              (telega-describe-msg-sender sender))))
        (telega-ins--with-face
            (telega-face-with-palette 'telega-msg-heading palette :background)
          (telega-ins--with-attrs (list :max (- dwidth (telega-current-column))
                                        :align 'left
                                        :elide t
                                        :elide-trail 20)
            ;; NOTE: if channel post has a signature, then use it instead
            ;; of username to shorten message header
            (let ((signature (telega-tl-str msg :author_signature)))
              (telega-ins--msg-sender sender
                :with-username-p (not signature))
              (when signature
                (telega-ins--with-face (telega-msg-sender-title-faces sender)
                  (telega-ins " --" signature))))


            ;; Sender tag or owner/admin badge
            (when (telega-user-p sender)
              (let* ((admin (telega-chat-admin-get chat sender))
                     (sender-tag (or (telega-tl-str msg :sender_tag)
                                     (telega-tl-str admin :custom_title)
                                     (when (plist-get admin :is_owner)
                                       (telega-i18n "lng_owner_badge"))
                                     (when admin
                                       (telega-i18n "lng_admin_badge")))))
                (when sender-tag
                  (telega-ins " ")
                  (telega-ins--with-style
                      (telega-box-button-style
                          (cond ((plist-get admin :is_owner) 'owner-sender-tag)
                                (admin 'admin-sender-tag)
                                (t 'sender-tag)))
                    (telega-ins sender-tag)))))

            ;; Sender's boost count
            (let ((boost-count (telega-tl-get0 msg :sender_boost_count)))
              (unless (zerop boost-count)
                (telega-ins--with-face (assq :foreground palette)
                  (telega-ins " " (telega-symbol 'boost))
                  (when (> boost-count 1)
                    (telega-ins-fmt "%d" boost-count)))))

            ;; Paid stars
            (let ((paid-stars (telega-tl-get0 msg :paid_message_star_count)))
              (unless (zerop paid-stars)
                (telega-ins " " (telega-symbol 'telegram-star))
                (telega-ins-fmt "%d" paid-stars)))

            ;; via <bot>
            (when-let* ((via-bot-user-id (telega-tl-get0 msg :via_bot_user_id))
                        (via-bot (unless (zerop via-bot-user-id)
                                   (telega-user-get via-bot-user-id)))
                        (bot-title (telega-ins--as-string
                                    ;; Use custom :action for clickable @bot link
                                    (telega-ins--text-button
                                        (telega-user-title via-bot 'username)
                                      'face 'telega-username
                                      :action (lambda (_msg_ignored)
                                                (telega-describe-user via-bot))))))
              (telega-ins " " (telega-i18n "lng_inline_bot_via"
                                :inline_bot bot-title)))

            ;; For <user>
            (when-let* ((bot-caller-id (plist-get msg :guest_bot_caller_id))
                        (bot-caller (telega-msg-sender bot-caller-id)))
              (telega-ins " " (telega-i18n "lng_guest_chat_for"
                                :user (telega-ins--as-string
                                       (telega-ins--msg-sender bot-caller)))))

            ;; Edited date
            (let ((edited-date (telega-tl-get0 msg :edit_date)))
              (unless (zerop edited-date)
                (telega-ins--with-face 'telega-shadow
                  (telega-ins " " (telega-i18n "lng_edited") " ")
                  (telega-ins--date (plist-get msg :edit_date)))))

            ;; Interaction info
            (telega-ins--msg-interaction-info msg chat)

            (when-let ((fav (telega-msg-favorite-p msg)))
              (telega-ins " " (telega-symbol 'favorite))
              ;; Also show comment to the favorite message
              (telega-ins--with-face 'telega-shadow
                (telega-ins-prefix "("
                  (when (telega-ins (plist-get fav :comment))
                    (telega-ins ")")))))

            ;; Maybe pinned message?
            (when (plist-get msg :is_pinned)
              (telega-ins " " (telega-symbol 'pin)))

            ;; message auto-deletion time
            (let ((auto-delete-in (telega-tl-get0 msg :auto_delete_in)))
              (unless (zerop auto-delete-in)
                (telega-ins " " (telega-symbol 'flames)
                            (telega-duration-human-readable auto-delete-in 1))))

            ;; AI summary
            (when (telega-tl-str msg :summary_language_code)
              (telega-ins " ")
              (telega-ins--text-button
                  (if (plist-get msg :telega-summary)
                      (telega-symbol 'summarize-out)
                    (telega-symbol 'summarize-in))
                'face 'telega-link
                'help-echo (if (plist-get msg :telega-summary)
                               "Disable AI summary"
                             "Enable AI summary")
                :action #'telega-msg-summarize))

            (when (numberp telega-debug)
              (telega-ins-fmt " (ID=%d)" (plist-get msg :id)))

            ;; Resend button in case message sent failed
            ;; Use custom :action to resend message
            (when-let ((send-state (plist-get msg :sending_state)))
              (when (and (eq (telega--tl-type send-state)
                             'messageSendingStateFailed)
                         (plist-get send-state :can_retry))
                (telega-ins " ")
                (telega-ins--ui-button "RESEND"
                  :action #'telega-msg-resend)))

            (when addon-inserter
              (cl-assert (functionp addon-inserter))
              (funcall addon-inserter msg))

            ;; Message's topic aligned to the right
            (when-let* ((topic (telega-msg-topic msg))
                        (show-topic-p
                         (telega-msg-match-p msg telega-msg-temex-show-topic))
                        (topic-title (telega-ins--as-string
                                      (telega-ins (telega-symbol 'topic))
                                      (telega-ins--topic-title topic
                                        :with-icon-p t
                                        :with-maybe-pin-p t))))
              (telega-ins--move-to-column
               (- dwidth (string-width topic-title)))
              (telega-ins--with-props
                  (list 'face 'telega-topic-button
                        :action #'telega-msg-show-topic-info
                        :help-echo "Show topic info")
                (telega-ins topic-title))))

          (when telega-msg-heading-trail
            (telega-ins--move-to-column dwidth))
          (telega-ins date-and-status)

          (telega-ins "\n")))))

  (setopt telega-chat-folders-insexp 'fr/telega-folders-insert-personalized)

  (setopt telega-notifications-msg-temex 'fr/telega-notifications-msg-notify-p)

  ;; WARN: TOS violation. Block sponsored messages.
  ;; sponsored - Fetch messages but don't draw them.
  ;; sponsored2 - Don't fetch messages.
  (when (or (modulep! +sponsored) (modulep! +sponsored2))
    (setopt telega-inserter-for-sponsored-msg-button #'ignore)

    (defadvice! fr/telega-chatbuf--sponsored-messages-fetch-without-display ()
      "Asynchronously fetch sponsored messages for the chatbuf without displaying them."
      :override #'telega-chatbuf--sponsored-messages-fetch
      (when (modulep! +sponsored)
        (let* ((chat telega-chatbuf--chat)
               (tsm-orig (plist-get chat :telega-sponsored-messages)))
          (plist-put chat :telega-sponsored-messages nil)
          (when (telega-chat-match-p chat '(type channel))
            (telega--getChatSponsoredMessages telega-chatbuf--chat
              (lambda (reply)
                (plist-put chat :telega-sponsored-messages reply))))))))

  (defun fr/telega-video-play-incrementally-mode ()
    "Toggle telega video play incrementally mode."
    (interactive)
    (setopt telega-video-play-incrementally (not telega-video-play-incrementally))
    (if telega-video-play-incrementally
        (message "Telega-Video-Play-Incrementally mode enabled")
      (message "Telega-Video-Play-Incrementally mode disabled")))

  (defun fr/telega-debug-mode ()
    "Toggle telega debug mode."
    (interactive)
    (setopt telega-debug (not telega-debug))
    (if telega-debug
        (message "Telega-Debug mode enabled")
      (message "Telega-Debug mode disabled")))

  ;; Recognize Telegram links for browse-url
  (setq browse-url-handlers
        (append '(("\\`tg:" . telega-browse-url)
                  ("\\`tonsite:" . telega-browse-url))
                browse-url-handlers))

  (set-popup-rule! (lambda (buf-name _action)
                     (and (or (string-match-p "^\\*Telega" buf-name)
                              (string-match-p "^\\*Telegram" buf-name))
                          (not (string= buf-name "*Telega Root*"))
                          (not (string= buf-name "*Telegram Messages Preview*"))))
    :actions '(fr/+popup-display-dynamic-side) :height .5 :width .5 :ttl 0 :select t :modeline t)

  (set-popup-rule! (regexp-quote "*Telegram Messages Preview*")
    :actions '(fr/+popup-display-dynamic-side) :height .5 :width .5 :ttl 0 :modeline t)


  (when (modulep! :editor evil)
    (advice-add 'telega-msg-reply :after #'fr/evil-insert-after-action))

  ;; TODO: Research needed. This kills telega after the frame is closed.
  ;; (add-hook 'telega-root-mode-hook (lambda () (setq-local doom-real-buffer-p t)))
  ;; (add-hook 'telega-chat-mode-hook (lambda () (setq-local doom-real-buffer-p t)))

  (define-abbrev! telega-chat-mode-abbrev-table
    "melinks"        "https://linktr.ee/frestein"
    "medot"          "https://codeberg.org/Frestein/dotfiles"
    "megit"          "https://codeberg.org/Frestein"
    "mehub"          "https://github.com/Frestein"
    "meberg"         "https://codeberg.org/Frestein"
    ";links"         "https://linktr.ee/frestein"
    ";dot"           "https://codeberg.org/Frestein/dotfiles"
    ";git"           "https://codeberg.org/Frestein"
    ";hub"           "https://github.com/Frestein"
    ";berg"          "https://codeberg.org/Frestein")

  (abbrev-table-put telega-chat-mode-abbrev-table :regexp "\\(?:^\\|\\<\\)\\(?1:[:;_].*\\|.*\\)")

  (add-hook 'telega-chat-mode-hook #'abbrev-mode)

  (defvar fr/telega-auto-abbrev-table nil
    "Auto-expanding abbrev table for Telega chat buffers.")

  (setq fr/telega-auto-abbrev-table
        (fr/auto-abbrev-make-table #'fr/telega-auto-abbrev-em-dash-enabled-p))

  (setq-hook! 'telega-chat-mode-hook
    fr/auto-abbrev-table fr/telega-auto-abbrev-table))

(when (modulep! +mnz)
  (use-package! telega-mnz
    :hook (telega-load  . global-telega-mnz-mode)
    :config
    (setopt telega-mnz-use-language-detection 32))

  (use-package! language-detection))

(use-package! telega-adblock
  :when (modulep! +adblock)
  :hook (telega-load  . telega-adblock-mode))

(use-package! telega-dired-dwim
  :when (modulep! :emacs dired)
  :after (dired telega))

(use-package! ol-telega
  :when (modulep! :lang org)
  :after (org telega)
  :config
  (add-to-list 'org-modules 'ol-telega))

(when (modulep! :editor evil)
  (after! evil-snipe
    (dolist (mode '(telega-root-mode telega-chat-mode telega-chatbuf-mode))
      (unless (memq mode evil-snipe-disabled-modes)
        (push mode evil-snipe-disabled-modes)))))

(add-hook! doom-after-modules-config :append #'fr/telega--init-map-h)
(add-hook! 'telega-chat-mode-hook :append #'fr/telega--init-map-h)
