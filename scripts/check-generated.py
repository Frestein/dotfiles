#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check generated file banners, Elisp headers, and ignore rules."""

import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]

BANNER_RE = re.compile(
    r"^\s*(?:#|;;|//)\s+Generated from (?P<source>.+?) - do not edit directly\.\s*$"
)
BANNER_WINDOW = 12

HEADER_RE = re.compile(
    r"^;;; (?P<path>\S+)(?: --- .*?)? -\*- (?P<cookies>[^\n]+?) -\*-$"
)


def tracked_files(repo_root: Path) -> list[str]:
    """Return tracked paths relative to REPO_ROOT."""
    result = subprocess.run(
        ["git", "ls-files", "-z"],
        cwd=repo_root,
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.decode(errors="replace").strip())
    return [path for path in result.stdout.decode().split("\0") if path]


def generated_files(repo_root: Path) -> list[str]:
    """Return tracked paths marked linguist-generated in REPO_ROOT."""
    files = tracked_files(repo_root)
    if not files:
        return []
    result = subprocess.run(
        ["git", "check-attr", "-z", "linguist-generated", "--", *files],
        cwd=repo_root,
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.decode(errors="replace").strip())
    return parse_generated_paths(result.stdout.decode())


def parse_generated_paths(output: str) -> list[str]:
    """Parse `git check-attr -z` output into generated paths."""
    parts = output.split("\0")
    generated = []
    for index in range(0, len(parts) - 2, 3):
        path, attribute, value = parts[index : index + 3]
        if attribute == "linguist-generated" and value == "true":
            generated.append(path)
    return generated


def find_banner(lines: list[str]) -> tuple[int, str] | None:
    """Return (line index, source) for the generated banner in LINES."""
    for index, line in enumerate(lines[:BANNER_WINDOW]):
        match = BANNER_RE.match(line)
        if match:
            return index, match.group("source")
    return None


def resolve_source(repo_root: Path, path: Path, source: str) -> Path | None:
    """Resolve the source path named by a generated file banner."""
    if source.startswith("{{"):
        return None
    root = repo_root.resolve()
    candidates = []
    for directory in path.resolve().parents:
        if directory == root:
            break
        candidates.append(directory / source)
    candidates.append(root / source)
    for candidate in candidates:
        try:
            candidate.resolve().relative_to(root)
        except ValueError:
            continue
        if candidate.is_file():
            return candidate
    return None


def find_visible_files(repo_root: Path) -> set[str]:
    """Return paths that ripgrep searches in REPO_ROOT."""
    result = subprocess.run(
        ["rg", "--files", "--hidden"],
        cwd=repo_root,
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode not in (0, 1):
        raise RuntimeError(result.stderr.strip())
    return set(result.stdout.splitlines())


def check_generated_file(
    repo_root: Path, rel: str, visible: set[str] | None = None
) -> list[str]:
    """Return banner and ignore errors for one generated file."""
    path = repo_root / rel
    if not path.is_file():
        return [f"{rel}: generated file is missing"]
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except UnicodeDecodeError:
        return [f"{rel}: generated file is not UTF-8 text"]
    errors = []
    banner = find_banner(lines)
    if banner is None:
        errors.append(
            f"{rel}: missing 'Generated from <source> - do not edit directly.' banner"
        )
    else:
        index, source = banner
        if index > 0 and not lines[index - 1].strip():
            errors.append(f"{rel}: blank line before generated banner")
        if index + 1 < len(lines) and lines[index + 1].strip():
            errors.append(f"{rel}: generated banner must be followed by a blank line")
        if resolve_source(repo_root, path, source) is None:
            errors.append(f"{rel}: generated banner source does not exist: {source}")
    if visible is not None and rel in visible:
        errors.append(f"{rel}: generated file is not ignored in .ignore")
    return errors


def check_generated(repo_root: Path) -> list[str]:
    """Return all generated file errors in REPO_ROOT."""
    visible = find_visible_files(repo_root)
    errors = []
    for rel in generated_files(repo_root):
        errors.extend(check_generated_file(repo_root, rel, visible))
    return errors


def check_elisp_header(rel: str, text: str) -> list[str]:
    """Return header errors for tracked Elisp file REL with TEXT."""
    lines = text.splitlines()
    if not lines:
        return [f"{rel}: empty Elisp file"]
    match = HEADER_RE.match(lines[0])
    if match is None:
        return [f"{rel}: missing ';;; <path> ... -*- cookie -*-' header"]
    errors = []
    declared = match.group("path")
    if rel.startswith(("home/dot_config/doom/modules/", "home/dot_config/doom/")):
        allowed = {rel}
        for marker in ("home/dot_config/doom/modules/", "home/dot_config/doom/"):
            if rel.startswith(marker):
                allowed.add(rel[len(marker) :])
        path_ok = declared in allowed
    else:
        path_ok = rel == declared or rel.endswith("/" + declared)
    if not path_ok:
        errors.append(f"{rel}: header path does not match file path: {declared}")
    cookies = match.group("cookies")
    if Path(rel).name == "packages.el":
        if "no-byte-compile: t" not in cookies:
            errors.append(f"{rel}: packages.el header lacks no-byte-compile")
    elif "lexical-binding: t" not in cookies:
        errors.append(f"{rel}: Elisp header lacks lexical-binding")
    return errors


def check_elisp_headers(repo_root: Path) -> list[str]:
    """Return header errors for all tracked configuration Elisp files."""
    errors = []
    for rel in tracked_files(repo_root):
        path = Path(rel)
        if path.suffix != ".el" or path.name.startswith("."):
            continue
        file_path = repo_root / rel
        if not file_path.is_file():
            continue
        errors.extend(check_elisp_header(rel, file_path.read_text(encoding="utf-8")))
    return errors


def main() -> int:
    """Run generated-file and Elisp header checks for the repository."""
    try:
        errors = check_generated(REPO_ROOT)
        errors.extend(check_elisp_headers(REPO_ROOT))
    except (OSError, RuntimeError) as error:
        print(error, file=sys.stderr)
        return 1
    for error in errors:
        print(error, file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
