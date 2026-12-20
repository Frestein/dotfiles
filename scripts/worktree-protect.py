#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Hide protected source files from linked git worktrees."""

import subprocess
import sys
from pathlib import Path


def run_git(args: list[str], cwd: Path) -> str:
    """Run a git command in CWD and return its stdout."""
    result = subprocess.run(
        ["git", *args],
        cwd=cwd,
        check=False,
        text=True,
        capture_output=True,
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip()
        raise RuntimeError(f"git {' '.join(args)} failed: {detail}")
    return result.stdout


def worktree_toplevel() -> Path:
    """Return the current worktree root."""
    return Path(run_git(["rev-parse", "--show-toplevel"], Path.cwd()).strip())


def main_worktree(current: Path) -> Path:
    """Return the main worktree path."""
    output = run_git(["worktree", "list", "--porcelain"], current)
    for line in output.splitlines():
        if line.startswith("worktree "):
            path = Path(line[len("worktree ") :])
            if not path.is_absolute():
                path = current / path
            return path.resolve()
    raise RuntimeError("no worktrees found")


def protected_paths(main: Path) -> list[str]:
    """Return index paths marked skip-worktree in MAIN."""
    output = run_git(["ls-files", "-v", "-z"], main)
    paths = []
    for entry in output.split("\0"):
        if not entry:
            continue
        tag, separator, path = entry.partition(" ")
        if separator and tag == "S":
            paths.append(path)
    return paths


def index_tags(worktree: Path) -> dict[str, str]:
    """Return the index tag for every tracked path in WORKTREE."""
    output = run_git(["ls-files", "-v", "-z"], worktree)
    tags = {}
    for entry in output.split("\0"):
        if not entry:
            continue
        tag, separator, path = entry.partition(" ")
        if separator:
            tags[path] = tag
    return tags


def is_dirty(worktree: Path, path: str) -> bool:
    """Return True if PATH has staged or unstaged changes."""
    output = run_git(
        ["status", "--porcelain", "--untracked-files=no", "--", path],
        worktree,
    )
    return bool(output.strip())


def remove_source(worktree: Path, path: str) -> bool:
    """Remove PATH from the working tree without following symlinks."""
    relative = Path(path)
    if relative.is_absolute() or ".." in relative.parts:
        raise RuntimeError(f"invalid protected path: {path}")
    target = worktree / relative
    if target.is_symlink():
        target.unlink()
        return True
    if target.is_dir():
        raise RuntimeError(f"protected path is a directory: {path}")
    if target.exists():
        target.unlink()
        return True
    return False


def source_exists(worktree: Path, path: str) -> bool:
    """Return True if PATH exists as a file or symlink."""
    target = worktree / path
    return target.is_symlink() or target.exists()


def protect_worktree(current: Path, main: Path) -> int:
    """Remove protected sources from linked worktree CURRENT."""
    protected = protected_paths(main)
    if not protected:
        print("No protected paths in the main worktree.")
        return 0
    tags = index_tags(current)
    paths = [path for path in protected if path in tags]
    errors = []
    removed = 0
    hidden = 0
    for path in paths:
        tag = tags[path]
        if tag != "S" and source_exists(current, path) and is_dirty(current, path):
            print(
                f"Skipping {path}: protected source has local changes",
                file=sys.stderr,
            )
            errors.append(path)
            continue
        removed += int(remove_source(current, path))
        if tag != "S":
            run_git(
                ["update-index", "--skip-worktree", "--", path],
                current,
            )
            hidden += 1
    print(f"Protected paths: {len(protected)}; hidden: {hidden}; removed: {removed}.")
    return 1 if errors else 0


def main() -> int:
    try:
        current = worktree_toplevel().resolve()
        main = main_worktree(current)
    except RuntimeError as err:
        print(f"error: {err}", file=sys.stderr)
        return 1
    if current == main:
        print("Main worktree: nothing to do.")
        return 0
    try:
        return protect_worktree(current, main)
    except RuntimeError as err:
        print(f"error: {err}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
