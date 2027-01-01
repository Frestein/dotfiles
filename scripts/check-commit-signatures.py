#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Reject pushes containing unsigned commits."""

from __future__ import annotations

import subprocess
import sys


def run_git(*args: str) -> str:
    result = subprocess.run(
        ["git", *args],
        capture_output=True,
        encoding="utf-8",
        check=False,
        text=True,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip() or f"git {' '.join(args)} failed")
    return result.stdout


def commits_for_push(lines: list[str]) -> list[str]:
    commits: set[str] = set()

    refs = [line.split() for line in lines if line.strip()]
    if not refs:
        output = run_git("rev-list", "HEAD", "--not", "--remotes")
        return output.splitlines()

    for parts in refs:
        if len(parts) != 4:
            continue
        _local_ref, local_sha, _remote_ref, remote_sha = parts
        if set(local_sha) == {"0"}:
            continue
        if set(remote_sha) == {"0"}:
            rev_args = [local_sha, "--not", "--remotes"]
        else:
            rev_args = [local_sha, "--not", remote_sha]
        commits.update(run_git("rev-list", *rev_args).splitlines())

    return sorted(commits)


def unsigned_commits(commits: list[str]) -> list[tuple[str, str, str]]:
    if not commits:
        return []
    output = run_git(
        "log",
        "--no-walk=unsorted",
        "--format=%H%x09%G?%x09%s",
        *commits,
    )
    bad: list[tuple[str, str, str]] = []
    for line in output.splitlines():
        sha, status, subject = line.split("\t", 2)
        if status != "G":
            bad.append((sha, status, subject))
    return bad


def main() -> int:
    try:
        commits = commits_for_push(sys.stdin.read().splitlines())
        bad = unsigned_commits(commits)
    except RuntimeError as error:
        print(error, file=sys.stderr)
        return 1

    if not bad:
        return 0

    print("refusing to push commits without a valid GPG signature:", file=sys.stderr)
    for sha, status, subject in bad:
        print(f"  {sha} [{status}] {subject}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
