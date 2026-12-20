#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Report pending chezmoi changes as Waybar custom-module JSON.

Set ``WAYBAR_CHEZMOI_STATE_DIR`` to override the directory holding the lock
file and the status cache.
"""

from __future__ import annotations

import fcntl
import html
import io
import json
import os
import signal
import subprocess
import sys
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path

STATUS_TIMEOUT = 30
MAX_TOOLTIP_ENTRIES = 20
STATUS_COMMAND = ("chezmoi", "status", "--path-style=relative")


def default_state_dir() -> Path:
    override = os.environ.get("WAYBAR_CHEZMOI_STATE_DIR")
    if override:
        return Path(override).expanduser()

    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    if runtime_dir and Path(runtime_dir).is_dir():
        return Path(runtime_dir)
    cache_home = Path(
        os.environ.get("XDG_CACHE_HOME", str(Path.home() / ".cache"))
    ).expanduser()
    return cache_home / "waybar-chezmoi"


STATE_DIR = default_state_dir()
LOCK_PATH = STATE_DIR / "waybar-chezmoi.lock"
CACHE_PATH = STATE_DIR / "waybar-chezmoi-status.json"


class StatusError(Exception):
    """A status collection error that is safe to show in Waybar."""


@dataclass(frozen=True)
class Entry:
    status: str
    path: str


@dataclass(frozen=True)
class Summary:
    total: int
    files: int
    modified: int
    added: int
    deleted: int
    scripts: int
    other: int
    attention: int
    mm: int


@dataclass(frozen=True)
class CachedStatus:
    payload: dict[str, str]
    checked_at: str


def parse_status(output: str) -> list[Entry]:
    entries: list[Entry] = []
    for line in output.splitlines():
        if not line:
            continue
        if len(line) < 4 or line[2] != " ":
            raise ValueError("Unexpected chezmoi status line")
        status = line[:2]
        if any(char not in " ADMR?" for char in status):
            raise ValueError("Unexpected chezmoi status code")
        path = line[3:]
        if not path:
            raise ValueError("Missing path in chezmoi status output")
        entries.append(Entry(status=status, path=path))
    return entries


def summarize(entries: list[Entry]) -> Summary:
    modified = sum(entry.status[1] == "M" for entry in entries)
    added = sum(entry.status[1] == "A" for entry in entries)
    deleted = sum(entry.status[1] == "D" for entry in entries)
    scripts = sum(entry.status[1] == "R" for entry in entries)
    return Summary(
        total=len(entries),
        files=len(entries) - scripts,
        modified=modified,
        added=added,
        deleted=deleted,
        scripts=scripts,
        other=len(entries) - modified - added - deleted - scripts,
        attention=sum(entry.status[0] != " " for entry in entries),
        mm=sum(entry.status == "MM" for entry in entries),
    )


def escape_text(value: str) -> str:
    value = value.replace("\r", "\\r").replace("\n", "\\n")
    return html.escape(value, quote=False)


def current_timestamp() -> str:
    return datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S")


def build_payload(entries: list[Entry], *, checked_at: str) -> dict[str, str]:
    summary = summarize(entries)
    if summary.total == 0:
        return {
            "text": "",
            "tooltip": "\r".join(
                [
                    "Chezmoi: synchronized",
                    f"Last successful check: {escape_text(checked_at)}",
                ]
            ),
            "class": "clean",
        }

    noun = "change" if summary.total == 1 else "changes"
    lines = [
        f"<b>Chezmoi: {summary.total} pending {noun}</b>",
        "",
        f"Files: {summary.files}",
        f"Modified (M): {summary.modified}",
        f"Added (A): {summary.added}",
        f"Deleted (D): {summary.deleted}",
        f"Scripts (R): {summary.scripts}",
        f"Needs attention (MM): {summary.mm}",
        f"Local target changes: {summary.attention}",
    ]
    if summary.other:
        lines.append(f"Other: {summary.other}")

    lines.append("")
    for entry in entries[:MAX_TOOLTIP_ENTRIES]:
        lines.append(f"{escape_text(entry.status)} {escape_text(entry.path)}")
    remaining = summary.total - MAX_TOOLTIP_ENTRIES
    if remaining > 0:
        lines.append(f"… and {remaining} more")

    lines.extend(
        [
            "",
            f"Last successful check: {escape_text(checked_at)}",
        ]
    )
    return {
        "text": str(summary.total),
        "tooltip": "\r".join(lines),
        "class": "attention" if summary.attention else "pending",
    }


def error_payload(message: str, *, last_success: str = "") -> dict[str, str]:
    lines = [
        "<b>Chezmoi status failed</b>",
        escape_text(message),
    ]
    if last_success:
        lines.extend(
            [
                "",
                f"Last successful check: {escape_text(last_success)}",
            ]
        )
    return {
        "text": "!",
        "tooltip": "\r".join(lines),
        "class": "error",
    }


def checking_payload() -> dict[str, str]:
    return {
        "text": "…",
        "tooltip": "Chezmoi status is already running",
        "class": "checking",
    }


def acquire_lock() -> io.TextIOBase | None:
    LOCK_PATH.parent.mkdir(parents=True, exist_ok=True)
    handle = LOCK_PATH.open("a+", encoding="utf-8")
    try:
        fcntl.flock(handle.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        handle.close()
        return None
    except OSError:
        handle.close()
        raise
    return handle


def read_cache() -> CachedStatus | None:
    try:
        data = json.loads(CACHE_PATH.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    if not isinstance(data, dict):
        return None

    payload = data.get("payload")
    checked_at = data.get("checked_at")
    if not isinstance(payload, dict) or not isinstance(checked_at, str):
        return None
    if any(
        not isinstance(payload.get(key), str) for key in ("text", "tooltip", "class")
    ):
        return None
    return CachedStatus(
        payload={key: payload[key] for key in ("text", "tooltip", "class")},
        checked_at=checked_at,
    )


def write_cache(payload: dict[str, str], *, checked_at: str) -> None:
    temporary = CACHE_PATH.with_name(f"{CACHE_PATH.name}.{os.getpid()}.tmp")
    data = {"payload": payload, "checked_at": checked_at}
    try:
        CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
        temporary.write_text(
            json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n",
            encoding="utf-8",
        )
        temporary.replace(CACHE_PATH)
    except OSError:
        try:
            temporary.unlink()
        except OSError:
            pass


def terminate_process(process: subprocess.Popen[str]) -> None:
    try:
        os.killpg(process.pid, signal.SIGTERM)
    except OSError:
        pass

    try:
        process.communicate(timeout=2)
        return
    except subprocess.TimeoutExpired:
        pass

    try:
        os.killpg(process.pid, signal.SIGKILL)
    except OSError:
        pass
    process.communicate()


def run_status() -> str:
    try:
        process = subprocess.Popen(
            STATUS_COMMAND,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            start_new_session=True,
        )
    except FileNotFoundError:
        raise StatusError("chezmoi executable not found") from None
    except OSError:
        raise StatusError("Could not start chezmoi status") from None

    try:
        stdout, _stderr = process.communicate(timeout=STATUS_TIMEOUT)
    except subprocess.TimeoutExpired:
        terminate_process(process)
        raise StatusError(
            f"chezmoi status timed out after {STATUS_TIMEOUT} seconds"
        ) from None

    if process.returncode != 0:
        raise StatusError(f"chezmoi status exited with code {process.returncode}")
    return stdout


def emit(payload: dict[str, str]) -> None:
    sys.stdout.write(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n"
    )
    sys.stdout.flush()


def collect_payload() -> dict[str, str]:
    try:
        entries = parse_status(run_status())
        checked_at = current_timestamp()
        payload = build_payload(entries, checked_at=checked_at)
    except StatusError as error:
        cached = read_cache()
        return error_payload(
            str(error),
            last_success=cached.checked_at if cached is not None else "",
        )
    except ValueError:
        return error_payload("Unexpected chezmoi status output")
    except Exception:  # noqa: BLE001 - Waybar must always receive JSON.
        return error_payload("Unexpected helper failure")

    write_cache(payload, checked_at=checked_at)
    return payload


def main() -> int:
    try:
        lock = acquire_lock()
    except OSError:
        emit(error_payload("Could not initialize runtime state"))
        return 0

    if lock is None:
        cached = read_cache()
        emit(cached.payload if cached is not None else checking_payload())
        return 0

    try:
        emit(collect_payload())
    finally:
        lock.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
