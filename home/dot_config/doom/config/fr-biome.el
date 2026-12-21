;;; fr-biome.el -*- lexical-binding: t; -*-

(when (modulep! :tools biome)
  (after! biome
    (require 'biome-coords)
    (setopt biome-query-coords fr/biome-query-coords)))
