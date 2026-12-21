;;; fr-www.el -*- lexical-binding: t; -*-

(setopt browse-url-text-browser (executable-find "cha"))

(after! eww
  (setopt eww-readable-urls '("lwn\\.net"))

  (setq-hook! 'eww-mode-hook doom-real-buffer-p t)

  (set-popup-rule! "^\\*.*eww\\*$"
    :actions '(fr/+popup-display-dynamic-side)
    :height .75 :width .5 :quit t :ttl nil :slot 1 :modeline t)
  (+popup-cleanup-rules-h)

  (defun fr/eww-browse-url-reuse-buffer (original-fn url &rest args)
    "If URL is already open in an EWW buffer, switch to it.
Otherwise call ORIGINAL-FN with URL and ARGS."
    (if-let ((buf (cl-find url (buffer-list)
                           :test 'string=
                           :key (lambda (b)
                                  (when (eq (buffer-local-value 'major-mode b) 'eww-mode)
                                    (with-current-buffer b
                                      (eww-current-url)))))))
        (pop-to-buffer buf)
      (apply original-fn url args)))

  (advice-add 'eww-browse-url :around #'fr/eww-browse-url-reuse-buffer)

  ;; IMHO, this is bad advice in my workflow
  (advice-remove 'eww #'+eww-open-in-fullscreen-if-interactive-a)

  (map! :map eww-mode-map
        [remap quit-window] nil ;; Delete remap to +eww/quit
        :n "Q" #'+eww/quit))

(setopt shr-color-visible-luminance-min 50)

(defcustom eww-urls '("www.opennet.ru" "lwn.net" "www.phoronix.com")
  "List of domains to open using EWW browser."
  :type '(repeat string)
  :group 'eww)

(defun fr/browse-url-function (url &rest args)
  "Open URL with EWW if the host matches a domain in `eww-urls',
otherwise open it with the default browser."
  (let ((host (url-host (url-generic-parse-url url))))
    (if (member host eww-urls)
        (eww-browse-url url)
      (apply #'browse-url-default-browser url args))))

(setopt browse-url-browser-function #'fr/browse-url-function)

(map! :leader
      (:prefix "o"
       :desc "Open URL using generic browser" "g" #'browse-url-generic
       :desc "Open URL" "w" #'browse-url))

(when (executable-find "rdrview")
  (after! eww
    (defcustom eww-rdrview-urls (regexp-opt '("www.opennet.ru" "www.phoronix.com"))
      "List of URLs to automatically enable `eww-rdrview-mode'."
      :type 'regexp
      :group 'eww)

    (define-minor-mode eww-rdrview-mode
      "Toggle whether to use `rdrview' to make EWW buffers more readable."
      :lighter " rdrview"
      (if eww-rdrview-mode
          (progn
            (setq eww-retrieve-command (list (executable-find "rdrview") "-T" "title,sitename,body" "-H"))
            (add-hook 'eww-after-render-hook #'eww-rdrview-update-title))
        (progn
          (setq eww-retrieve-command nil)
          (remove-hook 'eww-after-render-hook #'eww-rdrview-update-title))))

    (defun eww-rdrview-update-title ()
      "Change title key in `eww-data' with first line of buffer.
It should be the title of the web page as returned by `rdrview'."
      (save-excursion
        (goto-char (point-min))
        (plist-put eww-data :title (string-trim (thing-at-point 'line t))))
      (eww--after-page-change))

    (defun eww-rdrview-toggle-and-reload ()
      "Toggle `eww-rdrview-mode' and reload page in current EWW buffer."
      (interactive)
      (if eww-rdrview-mode (eww-rdrview-mode -1)
        (eww-rdrview-mode 1))
      (eww-reload))

    (defun eww-auto-rdrview ()
      "Enable `eww-rdrview-mode' only once for matching URLs."
      (let ((url (or (eww-current-url) "")))
        (when (and (string-match-p eww-rdrview-urls url)
                   (not eww-rdrview-mode))
          (eww-rdrview-toggle-and-reload))))

    (add-hook 'eww-after-render-hook #'eww-auto-rdrview)

    (defun fr/eww-readable (rdrview)
      "Toggle display of only the main \"readable\" parts of the current web page."
      (interactive "P" eww-mode)
      (if rdrview
          (eww-rdrview-toggle-and-reload)
        (eww-readable)))

    (map! :map eww-mode-map
          :n "R" #'fr/eww-readable)))

(when (modulep! :app rss)
  (defun fr/elfeed-open-and-update ()
    "Wrapper to load the `elfeed' db from disk before opening, force update search and feeds."
    (interactive)
    (elfeed)
    (revert-buffer)
    (elfeed-update))

  (after! elfeed
    (setopt elfeed-search-filter "@2week +unread +awesome -reddit ")
    (setopt elfeed-search-remain-on-entry '(browse show yank))
    (setopt elfeed-search-title-max-width 100)

    (set-popup-rule! "^\\*elfeed-entry"
      :actions '(fr/+popup-display-dynamic-side) :height .75 :width .5 :ttl 0 :slot 1 :modeline t)
    (+popup-cleanup-rules-h)

    (map! :map elfeed-show-mode-map
          :n "q" #'elfeed-kill-buffer
          :n [escape] #'elfeed-kill-buffer
          :n [return] #'elfeed-show-visit)

    (map! :map elfeed-search-mode-map
          :n "R" #'elfeed-update
          :n [tab] #'elfeed-search-show-entry
          (:localleader
           :desc "Update feeds" "u" #'elfeed-update)))

  (map! :leader
        (:prefix "A"
         :desc "Elfeed" "n" #'elfeed)))

(when (modulep! :app rss +org)
  (after! elfeed-org
    ;; INFO: https://github.com/remyhonig/elfeed-org/issues/99
    (defadvice! fix/rmh-elfeed-org-import-trees (tree-id)
      "Get trees with `:ID:' property or tag of value TREE-ID.
Return trees with TREE-ID as the value of the id property or
with a tag of the same value. Setting an `:ID:' property is not
recommended but I support it for backward compatibility of
current users."
      :override #'rmh-elfeed-org-import-trees
      (org-element-map
          (org-element-parse-buffer)
          'headline
        (lambda (h)
          (when (or (member tree-id (org-get-tags h))
                    (equal tree-id (org-element-property :ID h)))
            h))))))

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

(when (modulep! :app telega)
  ;; Autostart
  (fr/start-telega-in-background)

  (after! telega
    (setopt telega-emoji-font-family "Twemoji")

    (advice-add 'telega-server--ensure-build :around
                #'fr/telega-server-ensure-build-a)

    ;; Use MTProto TgWsProxy
    (when (fboundp 'fr/telega-add-proxy-tgwsproxy)
      (fr/telega-add-proxy-tgwsproxy t))

    ;; Ignore messages from blocked senders.
    ;; (add-hook 'telega-msg-ignore-predicates
    ;;           (telega-match-gen-predicate 'msg '(sender is-blocked)))
    ))

(when (modulep! :app xmpp)
  (after! jabber
    (when (modulep! :tools pass +auth)
      (defun fr/jabber-set-accout ()
        (setq jabber-account-list
              `(("frestein@jabber.ru"
                 (:password . ,(auth-source-pass-get 'secret "social/jabber.ru/fresteinart@gmail.com"))))))

      (if (daemonp)
          (add-hook! doom-first-input (fr/jabber-set-accout))
        (add-hook! doom-init-ui (fr/jabber-set-accout))))))
