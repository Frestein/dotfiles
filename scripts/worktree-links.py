#!/usr/bin/env python3
"""Create ignored hidden target-name aliases for chezmoi config files."""

import json
import subprocess
import sys
from pathlib import Path

PREFIXES = ("dot_", "private_", "readonly_", "exact_")
EXCLUDED_PREFIXES = (
    "encrypted_",
    "executable_",
    "run_",
    "once_",
    "onchange_",
    "after_",
    "before_",
    "remove_",
    "symlink_",
    "empty_",
    "modify_",
    "create_",
    "literal_",
)
EXCLUDED_SUFFIXES = (".tmpl", ".literal", ".asc")
EXCLUDED_TARGETS = {".gitignore"}
BLOCK_BEGIN = "# begin chezmoi-target-aliases"
BLOCK_END = "# end chezmoi-target-aliases"
MANIFEST_NAME = "chezmoi-links"


def run_git(cwd: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", "-C", str(cwd), *args],
        check=False,
        text=True,
        capture_output=True,
    )


def target_basename(name: str) -> str | None:
    """Return the target basename for an encoded source basename, or nil."""
    if name.endswith(EXCLUDED_SUFFIXES) or name.startswith(EXCLUDED_PREFIXES):
        return None
    target = name
    dotted = False
    while True:
        for prefix in PREFIXES:
            if target.startswith(prefix):
                target = target[len(prefix) :]
                if prefix == "dot_":
                    dotted = True
                break
        else:
            break
    if dotted:
        target = "." + target
    if (
        not target
        or not target.startswith(".")
        or target == name
        or target in EXCLUDED_TARGETS
    ):
        return None
    return target


def git_dir(repo_root: Path) -> Path:
    result = run_git(repo_root, "rev-parse", "--path-format=absolute", "--git-dir")
    if result.returncode != 0:
        raise RuntimeError((result.stderr or result.stdout).strip())
    return Path(result.stdout.strip())


def source_root(repo_root: Path) -> Path:
    root_file = repo_root / ".chezmoiroot"
    relative = ""
    if root_file.is_file():
        relative = root_file.read_text().strip()
    return repo_root / relative


def tracked_files(repo_root: Path) -> list[str]:
    result = run_git(repo_root, "ls-files", "-s", "-z")
    if result.returncode != 0:
        raise RuntimeError((result.stderr or result.stdout).strip())
    paths = []
    for entry in result.stdout.split("\0"):
        if not entry:
            continue
        meta, separator, path = entry.partition("\t")
        if not separator:
            continue
        mode = meta.split(" ", 1)[0]
        if mode in ("100644", "100755"):
            paths.append(path)
    return paths


def desired_aliases(repo_root: Path) -> dict[str, str]:
    source = source_root(repo_root)
    relative_root = source.relative_to(repo_root)
    aliases = {}
    for path in tracked_files(repo_root):
        if relative_root != Path(".") and not Path(path).is_relative_to(relative_root):
            continue
        source_path = repo_root / path
        if not source_path.exists() or source_path.parent == source:
            continue
        target = target_basename(source_path.name)
        if target is None:
            continue
        alias_rel = (source_path.parent / target).relative_to(repo_root).as_posix()
        source_rel = Path(path).as_posix()
        if alias_rel == source_rel:
            continue
        aliases[alias_rel] = source_rel
    return aliases


def read_manifest(path: Path) -> dict[str, str]:
    if not path.is_file():
        return {}
    try:
        data = json.loads(path.read_text())
    except (OSError, json.JSONDecodeError):
        return {}
    if not isinstance(data, dict):
        return {}
    return {
        str(key): str(value)
        for key, value in data.items()
        if isinstance(key, str) and isinstance(value, str)
    }


def write_manifest(path: Path, aliases: dict[str, str]) -> None:
    path.write_text(json.dumps(aliases, indent=2, sort_keys=True) + "\n")


def exclude_file(repo_root: Path) -> Path:
    result = run_git(
        repo_root, "rev-parse", "--path-format=absolute", "--git-path", "info/exclude"
    )
    if result.returncode != 0:
        raise RuntimeError((result.stderr or result.stdout).strip())
    path = Path(result.stdout.strip())
    if not path.is_absolute():
        path = repo_root / path
    return path


def update_exclude(repo_root: Path, aliases: dict[str, str]) -> None:
    path = exclude_file(repo_root)
    lines = path.read_text().splitlines() if path.is_file() else []
    managed = set()
    outside = []
    in_block = False
    for line in lines:
        if line == BLOCK_BEGIN:
            in_block = True
            continue
        if line == BLOCK_END:
            in_block = False
            continue
        if in_block:
            if line.strip():
                managed.add(line)
        else:
            outside.append(line)
    managed.update(aliases)
    if not managed and not outside:
        return
    block = [BLOCK_BEGIN, *sorted(managed), BLOCK_END]
    if not outside:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("\n".join(block) + "\n")
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join([*outside, *block]) + "\n")


def sync(repo_root: Path) -> tuple[int, int, int]:
    aliases = desired_aliases(repo_root)
    manifest_path = git_dir(repo_root) / MANIFEST_NAME
    previous = read_manifest(manifest_path)
    removed = 0
    updated = 0
    created = 0
    for alias_rel in sorted(set(previous) - set(aliases)):
        alias_path = repo_root / alias_rel
        if alias_path.is_symlink():
            alias_path.unlink()
            removed += 1
    for alias_rel, source_rel in sorted(aliases.items()):
        alias_path = repo_root / alias_rel
        source_path = repo_root / source_rel
        source_name = source_path.name
        if alias_path.is_symlink():
            target = alias_path.readlink()
            if (
                target == Path(source_name)
                or alias_path.resolve() == source_path.resolve()
            ):
                continue
            if alias_rel in previous:
                alias_path.unlink()
            else:
                raise RuntimeError(
                    f"alias already exists and is not managed: {alias_rel}"
                )
        elif alias_path.exists():
            raise RuntimeError(f"alias path already exists: {alias_rel}")
        alias_path.symlink_to(source_name)
        if alias_rel in previous:
            updated += 1
        else:
            created += 1
    write_manifest(manifest_path, aliases)
    update_exclude(repo_root, aliases)
    return len(aliases), created, removed + updated


def main() -> int:
    result = run_git(Path.cwd(), "rev-parse", "--show-toplevel")
    if result.returncode != 0:
        print(f"error: {(result.stderr or result.stdout).strip()}", file=sys.stderr)
        return 1
    repo_root = Path(result.stdout.strip()).resolve()
    try:
        total, created, cleaned = sync(repo_root)
    except (OSError, RuntimeError) as err:
        print(f"error: {err}", file=sys.stderr)
        return 1
    print(f"Target aliases: {total}; created: {created}; updated/removed: {cleaned}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
