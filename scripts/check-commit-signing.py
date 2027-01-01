#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Reject commits when Git signing is not configured."""

from __future__ import annotations

import subprocess
import sys


def git_config(name: str, *, boolean: bool = False) -> str:
    args = ["git", "config"]
    if boolean:
        args.append("--bool")
    args.extend(["--get", name])
    result = subprocess.run(args, capture_output=True, text=True, check=False)
    return result.stdout.strip() if result.returncode == 0 else ""


def main() -> int:
    signing = git_config("commit.gpgsign", boolean=True)
    if signing != "true":
        print(
            "commit signing is disabled (commit.gpgsign is not true)",
            file=sys.stderr,
        )
        return 1

    if not git_config("user.signingkey"):
        print("user.signingkey is not configured", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
