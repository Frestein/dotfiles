#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check OpenCode skill frontmatter, local links, and formatting."""

import re
import subprocess
import sys
import urllib.parse
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parents[1]
SKILL_ROOTS = (
    REPO_ROOT / "home/dot_config/opencode/skills",
    REPO_ROOT / ".agents/skills",
)
ID_PATTERN = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
LINK_PATTERN = re.compile(r"!?\[[^\]]*\]\(([^)]+)\)")
REF_LINK_PATTERN = re.compile(r"^\s*\[[^\]]+\]:\s*(\S+)")
SCHEME_PATTERN = re.compile(r"^[a-zA-Z][a-zA-Z0-9+.-]*:")


def entry_files(roots: tuple[Path, ...] = SKILL_ROOTS) -> list[Path]:
    """Return skill entry files (SKILL.md or flat *.md) under ROOTS."""
    entries = []
    for root in roots:
        if not root.is_dir():
            continue
        for child in sorted(root.iterdir()):
            if child.is_dir():
                skill_file = child / "SKILL.md"
                if skill_file.is_file():
                    entries.append(skill_file)
            elif child.is_file() and child.suffix == ".md":
                entries.append(child)
    return entries


def skill_identity(
    path: Path, roots: tuple[Path, ...] = SKILL_ROOTS
) -> tuple[str, Path] | None:
    """Return the skill ID and directory for PATH, or None outside ROOTS."""
    resolved = path.resolve()
    for root in roots:
        try:
            relative = resolved.relative_to(root)
        except ValueError:
            continue
        if len(relative.parts) == 1:
            return resolved.stem, resolved.parent
        return relative.parts[0], root / relative.parts[0]
    return None


def split_frontmatter(text: str) -> str | None:
    """Return the YAML frontmatter body, or None when it is absent."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return None
    for index, line in enumerate(lines[1:], 1):
        if line.strip() == "---":
            return "\n".join(lines[1:index])
    return None


def check_frontmatter(path: Path) -> list[str]:
    """Return frontmatter errors for the skill entry file PATH."""
    text = path.read_text(encoding="utf-8")
    raw = split_frontmatter(text)
    if raw is None:
        return [f"{path}: missing YAML frontmatter"]
    try:
        data = yaml.safe_load(raw)
    except yaml.YAMLError as error:
        return [f"{path}: invalid YAML frontmatter: {error}"]
    if not isinstance(data, dict):
        return [f"{path}: frontmatter is not a mapping"]
    description = data.get("description")
    if not isinstance(description, str) or not description.strip():
        return [f"{path}: missing or empty description"]
    return []


def link_destination(raw: str) -> str:
    """Extract the destination from a Markdown link target."""
    raw = raw.strip()
    if raw.startswith("<"):
        end = raw.find(">")
        if end != -1:
            return raw[1:end]
    match = re.match(r"(\S+?)(?:\s+[\"'].*[\"'])?$", raw)
    return match.group(1) if match else raw


def check_links(path: Path) -> list[str]:
    """Return errors for broken local Markdown links in PATH."""
    errors = []
    text = path.read_text(encoding="utf-8")
    targets = [match.group(1) for match in LINK_PATTERN.finditer(text)]
    targets += [match.group(1) for match in REF_LINK_PATTERN.finditer(text)]
    for raw in targets:
        target = link_destination(raw)
        if not target or target.startswith(("#", "~", "/")):
            continue
        if SCHEME_PATTERN.match(target) or target.startswith("//"):
            continue
        target = urllib.parse.unquote(target.split("#", 1)[0])
        if not target:
            continue
        if not (path.parent / target).resolve().exists():
            errors.append(f"{path}: broken local link: {raw}")
    return errors


def check_duplicate_ids(roots: tuple[Path, ...] = SKILL_ROOTS) -> list[str]:
    """Return errors for skill IDs that occur in more than one directory."""
    seen: dict[str, Path] = {}
    errors = []
    for entry in entry_files(roots):
        identity = skill_identity(entry, roots)
        if identity is None:
            continue
        skill_id, _ = identity
        if skill_id in seen:
            errors.append(
                f"{entry}: duplicate skill ID {skill_id!r} (also {seen[skill_id]})"
            )
        else:
            seen[skill_id] = entry
    return errors


def check_formatting(paths: list[Path]) -> list[str]:
    """Return errors when prettier rejects any Markdown file in PATHS."""
    markdown = [str(path) for path in paths if path.suffix == ".md"]
    if not markdown:
        return []
    result = subprocess.run(
        ["prettier", "--check", *markdown],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode == 0:
        return []
    output = (result.stdout + result.stderr).strip()
    return [f"prettier check failed:\n{output}"]


def main() -> int:
    """Check skill files passed on the command line, or all skill files."""
    if sys.argv[1:]:
        files = []
        for raw in sys.argv[1:]:
            path = Path(raw)
            if path.is_dir():
                files.extend(path.rglob("*.md"))
            elif path.is_file() and path.suffix == ".md":
                files.append(path)
        files = sorted({path.resolve() for path in files})
    else:
        files = []
        for root in SKILL_ROOTS:
            if root.is_dir():
                files.extend(root.rglob("*.md"))
        files = sorted(files)

    errors = []
    for path in files:
        identity = skill_identity(path)
        if identity is not None:
            skill_id, _ = identity
            if not ID_PATTERN.fullmatch(skill_id):
                errors.append(f"{path}: invalid skill ID {skill_id!r}")
            if path.name == "SKILL.md" or path.parent in SKILL_ROOTS:
                errors.extend(check_frontmatter(path))
        errors.extend(check_links(path))
    errors.extend(check_duplicate_ids())
    errors.extend(check_formatting(files))

    for error in errors:
        print(error, file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
