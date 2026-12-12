;;; layout-bindings.el --- Command bindings for non-Latin keyboard layouts -*- lexical-binding: t; -*-

;; Author: Frestein
;; Version: 0.1.0
;; Package-Requires: ((emacs "29.1"))
;; Keywords: i18n, convenience
;; URL: https://codeberg.org/Frestein/layout-bindings.el

;;; Commentary:

;; Keep command bindings usable with a non-Latin keyboard layout.
;;
;; This file currently provides the layout data and the baseline
;; `function-key-map' translation for modified keys and key prefixes.

;;; Code:

(require 'seq)

(defgroup layout-bindings nil
  "Use command bindings with a non-Latin keyboard layout."
  :group 'i18n
  :prefix "layout-bindings-")

(defcustom layout-bindings-layout 'ru-jcuken
  "Keyboard layout used for command translation."
  :type '(choice (const :tag "Russian ЙЦУКЕН" ru-jcuken)
                 (const :tag "Custom pairs" custom))
  :group 'layout-bindings)

(defcustom layout-bindings-custom-pairs nil
  "Alist of (ENGLISH . RUSSIAN) character pairs for a custom layout."
  :type '(alist :key-type character :value-type character)
  :group 'layout-bindings)

(defcustom layout-bindings-modifiers '(control meta super)
  "Modifiers to translate in `function-key-map'."
  :type '(repeat (choice (const control)
                         (const meta)
                         (const super)
                         (const hyper)
                         (const alt)
                         (const shift)))
  :group 'layout-bindings)

(defconst layout-bindings--ru-jcuken-pairs
  '((?` . ?ё) (?q . ?й) (?w . ?ц) (?e . ?у)
    (?r . ?к) (?t . ?е) (?y . ?н) (?u . ?г)
    (?i . ?ш) (?o . ?щ) (?p . ?з) (?[ . ?х)
    (?] . ?ъ) (?a . ?ф) (?s . ?ы) (?d . ?в)
    (?f . ?а) (?g . ?п) (?h . ?р) (?j . ?о)
    (?k . ?л) (?l . ?д) (?\; . ?ж) (?' . ?э)
    (?z . ?я) (?x . ?ч) (?c . ?с) (?v . ?м)
    (?b . ?и) (?n . ?т) (?m . ?ь) (?, . ?б)
    (?. . ?ю) (?/ . ?.) (?\\ . ?/) (?~ . ?Ё)
    (?Q . ?Й) (?W . ?Ц) (?E . ?У) (?R . ?К)
    (?T . ?Е) (?Y . ?Н) (?U . ?Г) (?I . ?Ш)
    (?O . ?Щ) (?P . ?З) (?{ . ?Х) (?} . ?Ъ)
    (?A . ?Ф) (?S . ?Ы) (?D . ?В) (?F . ?А)
    (?G . ?П) (?H . ?Р) (?J . ?О) (?K . ?Л)
    (?L . ?Д) (?: . ?Ж) (?\" . ?Э) (?Z . ?Я)
    (?X . ?Ч) (?C . ?С) (?V . ?М) (?B . ?И)
    (?N . ?Т) (?M . ?Ь) (?< . ?Б) (?> . ?Ю)
    (?? . ?,))
  "Alist of (ENGLISH . RUSSIAN) character pairs for ЙЦУКЕН.")

(defvar layout-bindings--saved-function-key-parent nil
  "Parent of `function-key-map' before enabling the mode.")

(defun layout-bindings--pairs ()
  "Return the configured list of (ENGLISH . RUSSIAN) pairs."
  (pcase layout-bindings-layout
    ('ru-jcuken layout-bindings--ru-jcuken-pairs)
    ('custom layout-bindings-custom-pairs)
    (_ layout-bindings--ru-jcuken-pairs)))

(defun layout-bindings--modifier-combinations (modifiers)
  "Return all combinations of MODIFIERS, including the empty one."
  (if (null modifiers)
      '(nil)
    (let ((rest (layout-bindings--modifier-combinations (cdr modifiers))))
      (append rest
              (mapcar (lambda (combination)
                        (cons (car modifiers) combination))
                      rest)))))

(defun layout-bindings--build-function-key-map ()
  "Build a `function-key-map' parent for the configured layout."
  (let ((map (make-sparse-keymap)))
    (dolist (pair (layout-bindings--pairs))
      (let ((english (car pair))
            (russian (cdr pair)))
        (dolist (modifiers (layout-bindings--modifier-combinations
                            layout-bindings-modifiers))
          (let ((from (event-convert-list (append modifiers (list russian))))
                (to (event-convert-list (append modifiers (list english)))))
            (define-key map (vector from) (vector to))))))
    map))

(defun layout-bindings--install-function-key-map ()
  "Install the layout translation map into `function-key-map'."
  (setq layout-bindings--saved-function-key-parent
        (keymap-parent function-key-map))
  (let ((map (layout-bindings--build-function-key-map)))
    (set-keymap-parent map layout-bindings--saved-function-key-parent)
    (set-keymap-parent function-key-map map)))

(defun layout-bindings--uninstall-function-key-map ()
  "Restore `function-key-map' to its previous parent."
  (set-keymap-parent function-key-map
                     layout-bindings--saved-function-key-parent)
  (setq layout-bindings--saved-function-key-parent nil))

(defun layout-bindings--enable ()
  "Enable layout-aware command bindings."
  (layout-bindings--install-function-key-map))

(defun layout-bindings--disable ()
  "Disable layout-aware command bindings."
  (layout-bindings--uninstall-function-key-map))

;;;###autoload
(define-minor-mode layout-bindings-mode
  "Toggle layout-aware command bindings globally."
  :global t
  :group 'layout-bindings
  (if layout-bindings-mode
      (layout-bindings--enable)
    (layout-bindings--disable)))

(provide 'layout-bindings)

;;; layout-bindings.el ends here
