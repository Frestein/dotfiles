;; SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

((vimrc-mode .
             ((eval .
                    (progn
                      (setq-local imenu-generic-expression
                                  '(("Subsection" "^\"[ \t]*-+\n\"[ \t]*\\(.+\\)\n\"[ \t]*-+" 1)
                                    ("Section" "^\"[ \t]*=+\n\"[ \t]*\\(.+\\)\n\"[ \t]*=+" 1))))))))
