;;; input/layout-bindings/config.el -*- lexical-binding: t; -*-

(load! "autoload/layout-bindings")

(setopt layout-bindings-layout 'ru-jcuken
        layout-bindings-modifiers '(control meta super))

(layout-bindings-mode 1)
