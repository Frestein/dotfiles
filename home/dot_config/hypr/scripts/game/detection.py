# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Detect game processes using Steam and Faugus launch markers."""

from __future__ import annotations

import os

MAX_ANCESTORS = 128
CACHE_LIMIT = 4096

STEAM_ENV_KEYS = {
    b"SteamAppId",
    b"SteamClientLaunch",
    b"SteamGameId",
}
FAUGUS_ENV_KEYS = {b"FAUGUSID"}
FAUGUS_CMDLINE_NAMES = {"faugus.runner", "umu-run"}


def read_proc_stat(pid: int, proc_root: str = "/proc") -> tuple[int, int] | None:
    try:
        with open(os.path.join(proc_root, str(pid), "stat"), "rb") as stat_file:
            data = stat_file.read()
    except OSError:
        return None
    right = data.rfind(b")")
    if right < 0:
        return None
    fields = data[right + 2 :].split()
    if len(fields) < 20:
        return None
    try:
        return int(fields[1]), int(fields[19])
    except ValueError:
        return None


def game_marker(pid: int, proc_root: str = "/proc") -> tuple[str, str | None] | None:
    steam = False
    steam_app_id: str | None = None
    steam_game_id: str | None = None
    faugus = False
    faugus_id: str | None = None
    try:
        with open(os.path.join(proc_root, str(pid), "environ"), "rb") as environ_file:
            environ = environ_file.read()
    except OSError:
        environ = b""
    for entry in environ.split(b"\0"):
        key, separator, value = entry.partition(b"=")
        if not separator or not value:
            continue
        text = value.decode(errors="ignore")
        if key == b"SteamAppId":
            steam = True
            steam_app_id = text
        elif key in STEAM_ENV_KEYS:
            steam = True
            if key == b"SteamGameId" and steam_game_id is None:
                steam_game_id = text
        elif key in FAUGUS_ENV_KEYS:
            faugus = True
            if faugus_id is None:
                faugus_id = text
        elif key == b"GAMEID" and value.startswith(b"umu-"):
            faugus = True
            if faugus_id is None:
                faugus_id = text.removeprefix("umu-")
    if steam:
        return "steam", steam_app_id or steam_game_id
    if faugus:
        return "faugus", faugus_id

    try:
        with open(os.path.join(proc_root, str(pid), "cmdline"), "rb") as cmdline_file:
            cmdline = cmdline_file.read()
    except OSError:
        return None
    for arg in cmdline.split(b"\0"):
        if not arg:
            continue
        text = arg.decode(errors="ignore")
        if os.path.basename(text) in FAUGUS_CMDLINE_NAMES or "faugus.runner" in text:
            return "faugus", None
    return None


def game_marker_kind(pid: int, proc_root: str = "/proc") -> str | None:
    marker = game_marker(pid, proc_root)
    return marker[0] if marker is not None else None


class GameDetector:
    def __init__(self, proc_root: str = "/proc") -> None:
        self.proc_root = proc_root
        self.marker_cache: dict[tuple[int, int], tuple[str, str | None] | None] = {}
        self.info_cache: dict[
            tuple[int, int],
            tuple[tuple[int, int], tuple[str, str | None]] | None,
        ] = {}

    def process_marker_info(
        self, pid: int, starttime: int
    ) -> tuple[str, str | None] | None:
        key = (pid, starttime)
        if key in self.marker_cache:
            return self.marker_cache[key]
        marker = game_marker(pid, self.proc_root)
        if len(self.marker_cache) > CACHE_LIMIT:
            self.marker_cache.clear()
        self.marker_cache[key] = marker
        return marker

    def process_marker(self, pid: int, starttime: int) -> str | None:
        marker = self.process_marker_info(pid, starttime)
        return marker[0] if marker is not None else None

    def game_info(
        self, pid: int
    ) -> tuple[tuple[int, int], tuple[str, str | None]] | None:
        stat = read_proc_stat(pid, self.proc_root)
        if stat is None:
            return None
        cache_key = (pid, stat[1])
        if cache_key in self.info_cache:
            return self.info_cache[cache_key]

        steam_info: tuple[tuple[int, int], tuple[str, str | None]] | None = None
        faugus_info: tuple[tuple[int, int], tuple[str, str | None]] | None = None
        current = pid
        seen: set[int] = set()
        for _ in range(MAX_ANCESTORS):
            if current <= 1 or current in seen:
                break
            seen.add(current)
            current_stat = (
                stat if current == pid else read_proc_stat(current, self.proc_root)
            )
            if current_stat is None:
                break
            ppid, starttime = current_stat
            marker = self.process_marker_info(current, starttime)
            if marker is not None:
                info = ((current, starttime), marker)
                if marker[0] == "steam":
                    steam_info = info
                elif marker[0] == "faugus":
                    faugus_info = info
            current = ppid

        info = steam_info or faugus_info
        if len(self.info_cache) > CACHE_LIMIT:
            self.info_cache.clear()
        self.info_cache[cache_key] = info
        return info

    def game_group(self, pid: int) -> tuple[int, int] | None:
        info = self.game_info(pid)
        return info[0] if info is not None else None
