;;; checkers/jinx/autoload/map.el -*- lexical-binding: t; -*-

;;;###autoload
(defun fr/jinx--init-map-h ()
  "Initialize jinx keybindings."
  (map! :leader
        (:prefix "t"
         :desc "Jinx mode" "j" #'jinx-mode))
  (map! :after jinx
        :map jinx-overlay-map
        "M-n" nil
        "M-p" nil
        "M-[" #'jinx-previous
        "M-]" #'jinx-next)
  (map! :after jinx
        :map jinx-repeat-map
        "M-n" nil
        "M-p" nil
        "M-[" #'jinx-previous
        "M-]" #'jinx-next))
