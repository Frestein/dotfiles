;;; app/telega/autoload/icons.el -*- lexical-binding: t; -*-
;;;###if (modulep! +icons)

;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Unified function to get icons with padding and color
(cl-defun fr/telega-icon (name &key color left-pad right-pad)
  "Return Nerd icon string with optional face and spaces."
  (let* ((set-name (progn (string-match "\\`nf-\\([a-z]+\\)-" name) (match-string 1 name)))
         (icon-set-name
          (cond
           ((member set-name '("md")) "mdicon")
           ((member set-name '("fa" "fae")) "faicon")
           ((member set-name '("cod")) "codicon")
           ((member set-name '("weather")) "wicon")
           ((member set-name '("oct")) "octicon")
           ((member set-name '("linux")) "flicon")
           ((member set-name '("seti" "custom")) "sucicon")
           ((member set-name '("pl" "ple" "pom")) "pomicon")
           ((member set-name '("iec")) "ipsicon")
           ((member set-name '("dev")) "devicon")))
         (icon-func (progn
                      (unless icon-set-name
                        (user-error "Unknown nerd icon set in %S" name))
                      (intern (concat "nerd-icons-" icon-set-name))))
         (icon (if color
                   (funcall icon-func name :face color)
                 (funcall icon-func name))))
    (when left-pad (setq icon (concat " " icon)))
    (when right-pad (setq icon (concat icon " ")))
    icon))

;;;###autoload
(defun fr/telega--setup-icons ()
  (setopt telega-emoji-use-images nil)

  (setopt telega-symbols-emojify
          (cl-reduce (lambda (emojify key)
                       (assq-delete-all key emojify))
                     '(checkmark heavy-checkmark
                       reply reply-quote forward
                       button-close forum verified
                       radiobox-off radiobox-on
                       checkbox-off checkbox-on
                       outline-close outline-open
                       button-left button-right
                       chat-list checklist
                       folder multiple-folders
                       reaction reaction-mark
                       rewind-backward rewind-forward
                       story story-reply
                       video video-chat-active video-chat-passive
                       ;; vbar-left vertical-bar horizontal-bar underline-bar
                       alarm attachment audio author-hidden bell boost bulp
                       contact distance eye failed favorite flames
                       game invoice leave-comment lightning lock location
                       member menu my-notes
                       pause pending phone photo pin poll play premium
                       right-arrow saved-messages-tag-end
                       telegram-star timer-clock typing)
                     :initial-value telega-symbols-emojify))

  (setopt telega-chat-prompt-insexp
          '(telega-ins--with-face (unless (telega-chatbuf-match-p 'can-send-or-post)
                                    'telega-shadow)
             (telega-chatbuf-prompt-ins-default-sender-avatar)
             (telega-chatbuf-prompt-ins-body)
             (when (or (telega-chatbuf-match-p 'has-default-sender)
                       (telega-chatbuf-match-p 'can-send-or-post))
               (telega-chatbuf-prompt-ins-chat-avatar))
             (telega-chatbuf-prompt-ins-topic 20 t)
             (telega-auto-translate--chatbuf-prompt-ins-translation)
             (telega-ins (fr/telega-icon "nf-fa-angle_right" :left-pad t :right-pad t)))) ; 

  (setopt telega-symbol-alarm                 (fr/telega-icon "nf-md-alarm_light_outline" :right-pad t) ; 󰯪
          telega-symbol-attachment            (fr/telega-icon "nf-md-attachment") ; 󰁦
          telega-symbol-audio                 (fr/telega-icon "nf-seti-audio") ; 
          telega-symbol-author-hidden         (fr/telega-icon "nf-fa-user_secret" :right-pad t) ; 
          telega-symbol-bell                  (fr/telega-icon "nf-oct-bell" :right-pad t) ; 
          telega-symbol-blocked               (fr/telega-icon "nf-md-block_helper" :color 'error)
          telega-symbol-boost                 (fr/telega-icon "nf-oct-rocket" :right-pad t) ; 
          telega-symbol-bulp                  (fr/telega-icon "nf-fa-lightbulb" :right-pad t) ; 
          telega-symbol-button-close          (fr/telega-icon "nf-md-close_box_outline") ; 󰅘
          telega-symbol-chat-list             (fr/telega-icon "nf-fa-comments_o" :right-pad t) ; 
          telega-symbol-checklist             (fr/telega-icon "nf-fa-tasks" :right-pad t) ; 
          telega-symbol-circle                (fr/telega-icon "nf-fa-circle_o") ; 
          telega-symbol-codeblock             (fr/telega-icon "nf-fa-code") ; 
          telega-symbol-contact               (fr/telega-icon "nf-fa-user_o" :right-pad t) ; 
          telega-symbol-copyright             (fr/telega-icon "nf-fa-copyright") ; 
          telega-symbol-credit-card           (fr/telega-icon "nf-fa-credit_card_alt") ; 
          telega-symbol-direct-messages       (fr/telega-icon "nf-md-message_outline") ; 󰍥
          telega-symbol-distance              (fr/telega-icon "nf-fa-ruler" :right-pad t) ; 
          telega-symbol-eye                   (fr/telega-icon "nf-oct-eye" :left-pad t) ; 
          telega-symbol-failed                (fr/telega-icon "nf-fa-circle_exclamation" :color 'error) ; 
          telega-symbol-favorite              (fr/telega-icon "nf-fa-star_o") ; 
          telega-symbol-flames                (fr/telega-icon "nf-oct-flame") ; 
          telega-symbol-forum                 (fr/telega-icon "nf-md-forum_outline") ; 󰠢
          telega-symbol-forward               (fr/telega-icon "nf-fa-share") ; 
          telega-symbol-game                  (fr/telega-icon "nf-cod-game" :right-pad t) ; 
          telega-symbol-invoice               (fr/telega-icon "nf-md-account_voice" :right-pad t) ; 󰗋
          telega-symbol-keyboard              (fr/telega-icon "nf-fa-keyboard" :right-pad t) ; 
          telega-symbol-leave-comment         (fr/telega-icon "nf-fa-comment_dots" :right-pad t) ; 
          telega-symbol-lightning             (fr/telega-icon "nf-fa-bolt" :right-pad t) ; 
          telega-symbol-location              (fr/telega-icon "nf-oct-location" :right-pad t) ; 
          telega-symbol-lock                  (fr/telega-icon "nf-oct-lock" :right-pad t) ; 
          telega-symbol-member                (fr/telega-icon "nf-fa-user_o" :right-pad t) ; 
          telega-symbol-mode                  ""
          telega-symbol-my-notes              (fr/telega-icon "nf-cod-notebook") ; 
          telega-symbol-menu                  (fr/telega-icon "nf-md-menu") ; 󰍜
          telega-symbol-online-status         (fr/telega-icon "nf-oct-dot_fill") ; 
          telega-symbol-outline-close         (fr/telega-icon "nf-md-menu_right") ; 󰍟
          telega-symbol-outline-open          (fr/telega-icon "nf-md-menu_down") ; 󰍝
          telega-symbol-pause                 (fr/telega-icon "nf-fa-pause_circle_o") ; 
          telega-symbol-pending               (fr/telega-icon "nf-md-timer_sand") ; 󰔟
          telega-symbol-phone                 (fr/telega-icon "nf-fa-phone" :right-pad t) ; 
          telega-symbol-photo                 (fr/telega-icon "nf-fa-image") ; 
          telega-symbol-pin                   (fr/telega-icon "nf-oct-pin" :color 'telega-shadow) ; 
          telega-symbol-play                  (fr/telega-icon "nf-oct-play") ; 
          telega-symbol-poll                  (fr/telega-icon "nf-fa-square_poll_horizontal") ; 
          telega-symbol-premium               (fr/telega-icon "nf-md-star_face" :left-pad t :color 'telega-blue) ; 󰦥
          telega-symbol-reaction              (fr/telega-icon "nf-cod-reactions") ; 
          telega-symbol-reaction-mark         (fr/telega-icon "nf-cod-reactions") ; 
          telega-symbol-reply                 (fr/telega-icon "nf-fa-reply") ; 
          telega-symbol-reply-quote           (concat (fr/telega-icon "nf-fa-reply") (fr/telega-icon "nf-fa-quote_right")) ; 
          telega-symbol-right-arrow           (fr/telega-icon "nf-fa-angles_right" :left-pad t :right-pad t) ; 
          telega-symbol-star                  (fr/telega-icon "nf-md-star" :color 'error) ; 󰓎
          telega-symbol-story                 (fr/telega-icon "nf-fa-circle") ; 
          telega-symbol-story-reply           (concat (fr/telega-icon "nf-fa-circle") (fr/telega-icon "nf-fa-reply")) ; 
          telega-symbol-telegram              (fr/telega-icon "nf-fae-telegram" :right-pad t :color '(italic telega-blue)) ; 
          telega-symbol-telegram-star         (fr/telega-icon "nf-md-star" :color '(:foreground "goldenrod")) ; 󰓎
          telega-symbol-timer-clock           (fr/telega-icon "nf-md-timer_outline" :right-pad t) ; 󰔛
          telega-symbol-topic                 " #"
          telega-symbol-typing                (fr/telega-icon "nf-fa-pen") ; 
          telega-symbol-verified              (fr/telega-icon "nf-cod-verified_filled" :right-pad t :color 'telega-blue) ; 
          telega-symbol-video                 (fr/telega-icon "nf-oct-video") ; 
          telega-symbol-video-chat            (fr/telega-icon "nf-md-video_outline") ; 󰯜
          telega-symbol-video-chat-active     (fr/telega-icon "nf-md-video_outline" :color 'success) ; 󰯜
          telega-symbol-video-chat-passive    (fr/telega-icon "nf-md-video_off_outline" :color 'telega-shadow) ; 󰯛
          telega-symbol-horizontal-bar        "─"
          telega-symbol-vertical-bar          "│"
          telega-symbol-folder                (fr/telega-icon "nf-md-folder_outline" :right-pad t) ; 󰉖
          telega-symbol-multiple-folders      (fr/telega-icon "nf-md-folder_multiple_outline" :right-pad t) ; 󰉕
          telega-symbol-checkmark             (fr/telega-icon "nf-md-check") ; 󰄬
          telega-symbol-heavy-checkmark       (fr/telega-icon "nf-md-check_all") ; 󰄭
          telega-symbol-checkbox-on           (fr/telega-icon "nf-oct-checkbox") ; 
          telega-symbol-checkbox-off          (fr/telega-icon "nf-seti-checkbox_unchecked") ; 
          telega-symbol-radiobox-on           (fr/telega-icon "nf-fa-circle") ; 
          telega-symbol-radiobox-off          (fr/telega-icon "nf-fa-circle_o") ; 
          telega-symbol-poll-options          (list (fr/telega-icon "nf-fa-circle_o") ; 
                                                    (fr/telega-icon "nf-fa-circle")) ; 
          telega-symbol-poll-multiple-options (list (fr/telega-icon "nf-seti-checkbox_unchecked") ; 
                                                    (fr/telega-icon "nf-oct-checkbox")) ; 
          telega-symbol-dice-list             (list (fr/telega-icon "nf-fa-dice") ; 
                                                    (fr/telega-icon "nf-md-dice_1") ; 󰇊
                                                    (fr/telega-icon "nf-md-dice_2") ; 󰇋
                                                    (fr/telega-icon "nf-md-dice_3") ; 󰇌
                                                    (fr/telega-icon "nf-md-dice_4") ; 󰇍
                                                    (fr/telega-icon "nf-md-dice_5") ; 󰇎
                                                    (fr/telega-icon "nf-md-dice_6")) ; 󰇏
          telega-folder-icons-alist `(("Airplane" . ,(fr/telega-icon "nf-fae-telegram" :right-pad t)) ; 
                                      ("All"      . ,(fr/telega-icon "nf-md-chat_outline" :right-pad t)) ; 󰻞
                                      ("Book"     . ,(fr/telega-icon "nf-fa-book" :right-pad t)) ; 
                                      ("Bots"     . ,(fr/telega-icon "nf-fa-robot" :right-pad t)) ; 
                                      ("Cat"      . ,(fr/telega-icon "nf-md-cat" :right-pad t)) ; 󰄛
                                      ("Channels" . ,(fr/telega-icon "nf-oct-megaphone" :right-pad t)) ; 
                                      ("Crown"    . ,(fr/telega-icon "nf-md-crown_outline" :right-pad t)) ; 󱇐
                                      ("Custom"   . ,(fr/telega-icon "nf-md-folder_outline" :right-pad t)) ; 󰉖
                                      ("Favorite" . ,(fr/telega-icon "nf-fa-star" :right-pad t)) ; 
                                      ("Flower"   . ,(fr/telega-icon "nf-md-flower" :right-pad t)) ; 󰉊
                                      ("Game"     . ,(fr/telega-icon "nf-cod-game" :right-pad t)) ; 
                                      ("Groups"   . ,(fr/telega-icon "nf-md-account_group_outline" :right-pad t)) ; 󰭘
                                      ("Home"     . ,(fr/telega-icon "nf-cod-home" :right-pad t)) ; 
                                      ("Light"    . ,(fr/telega-icon "nf-fa-lightbulb" :right-pad t)) ; 
                                      ("Like"     . ,(fr/telega-icon "nf-oct-thumbsup" :right-pad t)) ; 
                                      ("Love"     . ,(fr/telega-icon "nf-fa-heard_o" :right-pad t)) ; 
                                      ("Mask"     . ,(fr/telega-icon "nf-md-drama_masks" :right-pad t)) ; 󰴂
                                      ("Money"    . ,(fr/telega-icon "nf-fa-money_bill_1_wave" :right-pad t)) ; 
                                      ("Note"     . ,(fr/telega-icon "nf-md-notebook_outline" :right-pad t)) ; 󰺿
                                      ("Palette"  . ,(fr/telega-icon "nf-md-palette_outline" :right-pad t)) ; 󰸌
                                      ("Party"    . ,(fr/telega-icon "nf-fa-champagne_glasses" :right-pad t)) ; 
                                      ("Private"  . ,(fr/telega-icon "nf-fa-user_o" :right-pad t)) ; 
                                      ("Setup"    . ,(fr/telega-icon "nf-md-clipboard_text_outline" :right-pad t)) ; 󰨸
                                      ("Sport"    . ,(fr/telega-icon "nf-md-weight_lifter" :right-pad t)) ; 󱅝
                                      ("Study"    . ,(fr/telega-icon "nf-fa-graduation_cap" :right-pad t)) ; 
                                      ("Trade"    . ,(fr/telega-icon "nf-md-chart_bar" :right-pad t)) ; 󰄨
                                      ("Travel"   . ,(fr/telega-icon "nf-fa-suitcase" :right-pad t)) ; 
                                      ("Unmuted"  . ,(fr/telega-icon "nf-oct-bell" :right-pad t)) ; 
                                      ("Unread"   . ,(fr/telega-icon "nf-oct-checkbox" :right-pad t)) ; 
                                      ("Work"     . ,(fr/telega-icon "nf-fa-briefcase" :right-pad t)))) ; 

  (setq telega-chat-preview-mode-lighter
        (concat " " (telega-symbol 'mode) "Preview"))
  (setq telega-edit-file-mode-lighter
        (concat " " (telega-symbol 'mode) "Edit"))
  (setq telega-auto-translate-mode-lighter
        (concat " " (telega-symbol 'mode) "Translate"))
  (setq telega-chat-auto-fill-mode-lighter
        (concat " " (telega-symbol 'mode) "Auto-Fill"))
  (setq telega-highlight-text-mode-lighter
        (concat " " (telega-symbol 'mode) "Highlight"))
  (setq telega-squash-message-mode-lighter
        (concat " " (telega-symbol 'mode) "Squash"))
  (setq telega-play-media-sequence-mode-lighter
        (concat " " (telega-symbol 'mode) "Media Sequence"))
  (when (modulep! :app telega +mnz)
    (after! telega-mnz
      (setq telega-mnz-mode-lighter
            (concat " " (telega-symbol 'mode) "Mnz")))))
