;;; tools/chezmoi/autoload/map.el -*- lexical-binding: t; -*-
;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;;###autoload
(defun fr/chezmoi--init-map-h ()
  "Initialize chezmoi keybindings."
  (map! :leader
        (:prefix ("C" . "chezmoi")
         :desc "Find file in dotfiles" "f" #'chezmoi-find
         :desc "Browse dotfiles" "F" #'fr/chezmoi-browse-dotfiles
         :desc "Sync file" "w" #'chezmoi-write
         :desc "Sync files" "W" #'chezmoi-sync-files
         :desc "Show status" "s" #'fr/chezmoi-status
         :desc "Show diff" "d" #'chezmoi-diff
         :desc "Ediff file" "e" #'chezmoi-ediff
         :desc "Ediff merge file" "E" #'lil/chezmoi-ediff-merge
         :desc "Merge file" "m" #'lil/chezmoi-merge
         :desc "Open source/target" "o" #'chezmoi-open-other
         :desc "Toggle display templates" "t" #'chezmoi-template-buffer-display
         :desc "Ripgrep" "g" #'fr/chezmoi-ripgrep
         ((:when (modulep! :tools magit))
          :desc "Magit status" "S" #'chezmoi-magit-status))
        (:prefix "s"
         :desc "Find file in dotfiles" "c" #'chezmoi-find
         :desc "Browse dotfiles" "C" #'fr/chezmoi-browse-dotfiles))

  (after! dired
    (map! :map dired-mode-map
          :localleader
          "c" nil
          (:prefix ("c" . "chezmoi")
           :desc "Add marked" "a" #'chezmoi-dired-add-marked-files
           :desc "Re-add marked" "A" #'fr/chezmoi-dired-re-add-marked-files))))
