;; -*- no-byte-compile: t; -*-
;;; tools/zox/packages.el

(when (executable-find "zoxide")
  (package! zox :recipe (:host codeberg :repo "Frestein/zox.el")))

;; Doom's eshell module installs eshell-z, which defines `eshell/z' and
;; `pcomplete/z' and tracks directories in its own database.
(when (modulep! :term eshell)
  (package! eshell-z :disable t))
