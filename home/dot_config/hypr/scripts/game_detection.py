# SPDX-FileCopyrightText: 2026 Frestein <fresteinart@gmail.com>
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


def game_marker_kind(pid: int, proc_root: str = "/proc") -> str | None:
    steam = False
    faugus = False
    try:
        with open(os.path.join(proc_root, str(pid), "environ"), "rb") as environ_file:
            environ = environ_file.read()
    except OSError:
        environ = b""
    for entry in environ.split(b"\0"):
        key, separator, value = entry.partition(b"=")
        if not separator or not value:
            continue
        if key in STEAM_ENV_KEYS:
            steam = True
        elif key in FAUGUS_ENV_KEYS or (key == b"GAMEID" and value.startswith(b"umu-")):
            faugus = True
    if steam:
        return "steam"
    if faugus:
        return "faugus"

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
            return "faugus"
    return None


class GameDetector:
    def __init__(self, proc_root: str = "/proc") -> None:
        self.proc_root = proc_root
        self.marker_cache: dict[tuple[int, int], str | None] = {}
        self.group_cache: dict[tuple[int, int], tuple[int, int] | None] = {}

    def process_marker(self, pid: int, starttime: int) -> str | None:
        key = (pid, starttime)
        if key in self.marker_cache:
            return self.marker_cache[key]
        marker = game_marker_kind(pid, self.proc_root)
        if len(self.marker_cache) > CACHE_LIMIT:
            self.marker_cache.clear()
        self.marker_cache[key] = marker
        return marker

    def game_group(self, pid: int) -> tuple[int, int] | None:
        stat = read_proc_stat(pid, self.proc_root)
        if stat is None:
            return None
        cache_key = (pid, stat[1])
        if cache_key in self.group_cache:
            return self.group_cache[cache_key]

        steam_group: tuple[int, int] | None = None
        faugus_group: tuple[int, int] | None = None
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
            marker = self.process_marker(current, starttime)
            if marker == "steam":
                steam_group = (current, starttime)
            elif marker == "faugus":
                faugus_group = (current, starttime)
            current = ppid

        group = steam_group or faugus_group
        if len(self.group_cache) > CACHE_LIMIT:
            self.group_cache.clear()
        self.group_cache[cache_key] = group
        return group
