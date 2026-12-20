#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check that commit message subject and body lines stay within 72 characters.

Git calls commit-msg hooks with the raw editor buffer. With `--verbose` it
contains the diff below the scissors line, and status comments may be present.
Validate only the text Git would keep after its own cleanup.
"""

import re
import subprocess
import sys
from pathlib import Path

MAX_WIDTH = 72
DEFAULT_COMMENT = "#"
COMMENT_CANDIDATES = "#;@!$%^&|:"
CUT_LINE = "------------------------ >8 ------------------------"
URL_LINE = re.compile(r"^\s*https?://\S+\s*$")


def git_config(name: str) -> str:
    result = subprocess.run(
        ["git", "config", "--get", name],
        capture_output=True,
        text=True,
        check=False,
    )
    return result.stdout.strip() if result.returncode == 0 else ""


def configured_comment_prefix() -> str | None:
    """Return the configured comment prefix, or None for unresolved auto."""
    comment_string = git_config("core.commentString")
    if comment_string:
        return comment_string
    comment_char = git_config("core.commentChar")
    if not comment_char:
        return DEFAULT_COMMENT
    if comment_char == "auto":
        return None
    return comment_char


def find_scissors(lines: list[str], prefix: str | None) -> tuple[list[str], str | None]:
    """Cut the buffer at Git's scissors line and return the active prefix."""
    if prefix is not None:
        marker = f"{prefix} {CUT_LINE}"
        for index, line in enumerate(lines):
            if line == marker:
                return lines[:index], prefix
        return lines, prefix

    suffix = f" {CUT_LINE}"
    for index, line in enumerate(lines):
        if not line.endswith(suffix):
            continue
        candidate = line[: -len(suffix)]
        if len(candidate) == 1 and not candidate.isspace():
            return lines[:index], candidate
    return lines, None


def check_message(
    text: str, comment: str | None = DEFAULT_COMMENT
) -> list[tuple[int, int]]:
    """Return (line number, width) for subject/body lines over MAX_WIDTH."""
    lines, prefix = find_scissors(text.splitlines(), comment)
    prefixes = tuple(COMMENT_CANDIDATES) if prefix is None else (prefix,)

    kept: list[tuple[int, str]] = []
    for number, line in enumerate(lines, 1):
        if any(line.startswith(item) for item in prefixes):
            continue
        line = line.rstrip()
        if line:
            kept.append((number, line))

    if not kept:
        return []

    violations = []
    subject_number, subject = kept[0]
    if len(subject) > MAX_WIDTH:
        violations.append((subject_number, len(subject)))

    for number, line in kept[1:]:
        if URL_LINE.match(line):
            continue
        if len(line) > MAX_WIDTH:
            violations.append((number, len(line)))
    return violations


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: check-commit-body.py <commit-message-file>", file=sys.stderr)
        return 2

    text = Path(sys.argv[1]).read_text(encoding="utf-8")
    bad = check_message(text, configured_comment_prefix())
    for number, length in bad:
        print(
            f"commit message line {number} is {length} chars (max {MAX_WIDTH})",
            file=sys.stderr,
        )
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
