#!/usr/bin/env python3
"""Check that commit message body lines stay within 72 characters.

Git calls commit-msg hooks with the raw editor buffer: with `--verbose` it
still contains the diff below the scissors line. Validate only the text Git
would keep after its own cleanup, so a verbose diff is never a false positive.
"""

import re
import subprocess
import sys
from collections.abc import Iterator
from pathlib import Path

MAX_WIDTH = 72
DEFAULT_COMMENT_CHAR = "#"
URL_LINE = re.compile(r"^\s*https?://\S+\s*$")
ANY_SCISSORS_LINE = re.compile(r"^\s*(\S)\s*-{5,}\s*>8\s*-{5,}\s*$", re.MULTILINE)


def scissors_line(comment: str) -> re.Pattern[str]:
    """Match Git's scissors line for the given comment character."""
    return re.compile(rf"^\s*{re.escape(comment)}\s*-{{5,}}\s*>8\s*-{{5,}}\s*$")


def configured_comment_char(text: str) -> str:
    """Resolve core.commentChar, using the scissors line when Git picked it automatically."""
    result = subprocess.run(
        ["git", "config", "--get", "core.commentChar"],
        capture_output=True,
        text=True,
        check=False,
    )
    char = result.stdout.strip()
    if char and char != "auto":
        return char

    # With `auto` Git chooses the character before adding its own comment lines,
    # so the buffer alone cannot reproduce that choice. The scissors line, when
    # present, reveals it; otherwise fall back to Git's default.
    match = ANY_SCISSORS_LINE.search(text)
    return match.group(1) if match else DEFAULT_COMMENT_CHAR


def body_lines(text: str, comment: str) -> Iterator[tuple[int, str]]:
    """Yield original line numbers and the body lines Git would keep."""
    scissors = scissors_line(comment)
    subject_seen = False
    for number, line in enumerate(text.splitlines(), 1):
        if scissors.match(line):
            break
        if line.lstrip().startswith(comment):
            continue
        line = line.rstrip()
        if not line or URL_LINE.match(line):
            continue
        if not subject_seen:
            subject_seen = True
            continue
        yield number, line


def check_message(
    text: str, comment: str = DEFAULT_COMMENT_CHAR
) -> list[tuple[int, int]]:
    """Return (line number, width) for every body line over MAX_WIDTH."""
    return [
        (number, len(line))
        for number, line in body_lines(text, comment)
        if len(line) > MAX_WIDTH
    ]


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: check-commit-body.py <commit-message-file>", file=sys.stderr)
        return 2

    text = Path(sys.argv[1]).read_text(encoding="utf-8")
    bad = check_message(text, configured_comment_char(text))
    for number, length in bad:
        print(
            f"commit body line {number} is {length} chars (max {MAX_WIDTH})",
            file=sys.stderr,
        )
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
