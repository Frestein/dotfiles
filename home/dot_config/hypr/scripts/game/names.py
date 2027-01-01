# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Resolve game names into unique Hyprland workspace slugs."""

from __future__ import annotations

import os
import re
import unicodedata
from collections.abc import Sequence

STEAM_APP_ID_PATTERNS = (
    re.compile(r"rungameid/(\d+)"),
    re.compile(r"-applaunch\s+(\d+)"),
)
FAUGUS_GAME_PATTERN = re.compile(r"--game(?:=|\s+)['\"]?([^\s'\"]+)")
MANIFEST_NAME_PATTERN = re.compile(r'"name"\s+"([^"]+)"')
MAX_SLUG_LENGTH = 64


def slugify_game_name(name: str, fallback: str) -> str:
    normalized = unicodedata.normalize("NFKC", name).strip().lower()
    chars = [char if char.isalnum() else "-" for char in normalized]
    slug = "-".join(part for part in "".join(chars).split("-") if part)
    if len(slug) > MAX_SLUG_LENGTH:
        slug = slug[:MAX_SLUG_LENGTH].rstrip("-")
    return slug or fallback


def application_dirs() -> list[str]:
    home = os.path.expanduser("~")
    data_home = os.environ.get("XDG_DATA_HOME", os.path.join(home, ".local/share"))
    data_dirs = os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share")
    candidates = [os.path.join(data_home, "applications")]
    for directory in data_dirs.split(":"):
        if directory:
            candidates.append(
                os.path.join(os.path.expanduser(directory), "applications")
            )
    candidates.extend(
        [
            os.path.join(home, ".local/share/flatpak/exports/share/applications"),
            "/var/lib/flatpak/exports/share/applications",
        ]
    )
    result: list[str] = []
    seen: set[str] = set()
    for path in candidates:
        resolved = os.path.realpath(path)
        if resolved in seen or not os.path.isdir(path):
            continue
        seen.add(resolved)
        result.append(path)
    return result


def steam_manifest_dirs() -> list[str]:
    home = os.path.expanduser("~")
    candidates = [
        os.path.join(home, ".local/share/Steam/steamapps"),
        os.path.join(home, ".steam/steam/steamapps"),
        os.path.join(home, ".steam/root/steamapps"),
        os.path.join(home, ".var/app/com.valvesoftware.Steam/data/Steam/steamapps"),
    ]
    result: list[str] = []
    seen: set[str] = set()
    for path in candidates:
        resolved = os.path.realpath(path)
        if resolved in seen or not os.path.isdir(path):
            continue
        seen.add(resolved)
        result.append(path)
    return result


def parse_desktop_games(
    path: str,
) -> tuple[str, list[str], str | None] | None:
    name = ""
    exec_line = ""
    in_desktop = False
    try:
        with open(path, encoding="utf-8", errors="ignore") as desktop_file:
            lines = desktop_file.read().splitlines()
    except OSError:
        return None
    for line in lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            if in_desktop:
                break
            in_desktop = stripped == "[Desktop Entry]"
            continue
        if not in_desktop:
            continue
        key, separator, value = stripped.partition("=")
        if not separator:
            continue
        if key == "Name" and not name:
            name = value.strip()
        elif key == "Exec" and not exec_line:
            exec_line = value.strip()
    if not name or not exec_line:
        return None
    steam_ids: list[str] = []
    for pattern in STEAM_APP_ID_PATTERNS:
        for match in pattern.finditer(exec_line):
            if match.group(1) not in steam_ids:
                steam_ids.append(match.group(1))
    faugus_match = FAUGUS_GAME_PATTERN.search(exec_line)
    faugus_id = faugus_match.group(1) if faugus_match else None
    return name, steam_ids, faugus_id


class GameNameResolver:
    def __init__(
        self,
        app_dirs: Sequence[str] | None = None,
        manifest_dirs: Sequence[str] | None = None,
    ) -> None:
        self.app_dirs = list(app_dirs) if app_dirs is not None else application_dirs()
        self.manifest_dirs = (
            list(manifest_dirs) if manifest_dirs is not None else steam_manifest_dirs()
        )
        self.loaded = False
        self.steam_names: dict[str, str] = {}
        self.faugus_names: dict[str, str] = {}
        self.group_workspaces: dict[tuple[int, int], str] = {}
        self.slug_owners: dict[str, object] = {}

    def load(self) -> None:
        if self.loaded:
            return
        self.loaded = True
        for directory in self.app_dirs:
            try:
                with os.scandir(directory) as iterator:
                    paths = sorted(
                        entry.path
                        for entry in iterator
                        if entry.name.endswith(".desktop")
                    )
            except OSError:
                continue
            for path in paths:
                parsed = parse_desktop_games(path)
                if parsed is None:
                    continue
                name, steam_ids, faugus_id = parsed
                for steam_id in steam_ids:
                    self.steam_names.setdefault(steam_id, name)
                if faugus_id:
                    self.faugus_names.setdefault(faugus_id, name)
        for directory in self.manifest_dirs:
            try:
                with os.scandir(directory) as iterator:
                    paths = sorted(
                        entry.path
                        for entry in iterator
                        if entry.name.startswith("appmanifest_")
                        and entry.name.endswith(".acf")
                    )
            except OSError:
                continue
            for path in paths:
                match = re.match(r"appmanifest_(\d+)\.acf$", os.path.basename(path))
                if match is None:
                    continue
                try:
                    with open(path, encoding="utf-8", errors="ignore") as acf:
                        name_match = MANIFEST_NAME_PATTERN.search(acf.read())
                except OSError:
                    continue
                if name_match is not None and match.group(1) not in self.steam_names:
                    self.steam_names[match.group(1)] = name_match.group(1)

    @staticmethod
    def meaningful_text(value: object) -> str:
        text = " ".join(str(value or "").split())
        lowered = text.lower().strip(".… ")
        if not text or lowered == "loading":
            return ""
        return text

    def name_for(
        self,
        marker: tuple[str, str | None],
        title: object,
        window_class: object,
    ) -> str:
        kind, game_id = marker
        if game_id:
            if kind == "steam":
                name = self.steam_names.get(game_id)
            else:
                name = self.faugus_names.get(game_id)
            if name:
                return name
        for value in (title, window_class):
            text = self.meaningful_text(value)
            if text:
                return text
        return ""

    def workspace_for(
        self,
        group: tuple[int, int],
        marker: tuple[str, str | None],
        title: object,
        window_class: object,
    ) -> str:
        cached = self.group_workspaces.get(group)
        if cached is not None:
            return cached
        self.load()
        name = self.name_for(marker, title, window_class)
        fallback = f"game-{group[0]}"
        slug = slugify_game_name(name, fallback)
        kind, game_id = marker
        owner: object = (kind, game_id) if game_id else ("group", group)
        existing_owner = self.slug_owners.get(slug)
        if existing_owner is not None and existing_owner != owner:
            suffix = game_id or str(group[0])
            base = f"{slug}-{suffix}"
            slug = slugify_game_name(base, fallback)
            counter = 2
            while slug in self.slug_owners and self.slug_owners[slug] != owner:
                slug = slugify_game_name(f"{base}-{counter}", fallback)
                counter += 1
        self.slug_owners[slug] = owner
        self.group_workspaces[group] = slug
        return slug
