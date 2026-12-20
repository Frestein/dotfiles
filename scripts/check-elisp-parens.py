#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check Emacs Lisp files for balanced parentheses."""

import json
import subprocess
import sys


def main() -> int:
    failed = []
    for path in sys.argv[1:]:
        form = f"(progn (find-file {json.dumps(path)}) (check-parens))"
        result = subprocess.run(
            ["emacs", "--batch", "-Q", "--eval", form],
            capture_output=True,
            check=False,
            text=True,
        )
        if result.returncode != 0:
            failed.append(path)
            print(f"{path}: unbalanced parentheses", file=sys.stderr)
            if result.stderr:
                print(result.stderr.rstrip(), file=sys.stderr)
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
