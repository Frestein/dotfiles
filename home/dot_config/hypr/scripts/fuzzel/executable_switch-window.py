#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Pick a Hyprland window with fuzzel and focus it."""

from __future__ import annotations

import json
import os
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any

HYPRCTL_TIMEOUT = 3.0
ICON_FALLBACK = "application-x-executable"
FUZZEL_ARGS = (
    "fuzzel",
    "-d",
    "--minimal-lines",
    "-p",
    " ",
    "--placeholder",
    "Choose window",
    "-w",
    "85",
    "--with-nth={3} {4}",
    "--accept-nth=1",
    "--only-match",
)


def sanitize_field(value: Any) -> str:
    text = "" if value is None else str(value)
    return " ".join(
        text.replace("\t", " ").replace("\r", " ").replace("\n", " ").split()
    )


def application_dirs() -> list[Path]:
    data_home = Path(
        os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))
    ).expanduser()
    data_dirs = os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share")
    candidates = [data_home / "applications"]
    for directory in data_dirs.split(":"):
        if directory:
            candidates.append(Path(directory).expanduser() / "applications")
    candidates.extend(
        [
            Path.home() / ".local/share/flatpak/exports/share/applications",
            Path("/var/lib/flatpak/exports/share/applications"),
        ]
    )
    result: list[Path] = []
    seen: set[Path] = set()
    for path in candidates:
        resolved = path.resolve()
        if resolved in seen or not path.is_dir():
            continue
        seen.add(resolved)
        result.append(path)
    return result


def parse_desktop_file(path: Path) -> tuple[str, str, str] | None:
    name = ""
    wm_class = ""
    icon = ""
    in_desktop = False
    try:
        lines = path.read_text(encoding="utf-8", errors="ignore").splitlines()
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
        value = value.strip()
        if key == "Name" and not name:
            name = value
        elif key == "StartupWMClass" and not wm_class:
            wm_class = value
        elif key == "Icon" and not icon:
            icon = value.strip('"')
    if not icon:
        return None
    if icon.startswith("~/"):
        icon = str(Path.home() / icon[2:])
    return name, wm_class, icon


class IconIndex:
    def __init__(self) -> None:
        self.by_wm_class: dict[str, str] = {}
        self.by_stem: dict[str, str] = {}
        self.by_name: dict[str, str] = {}

    def add_desktop_file(self, path: Path) -> None:
        parsed = parse_desktop_file(path)
        if parsed is None:
            return
        name, wm_class, icon = parsed
        stem = path.name.removesuffix(".desktop").strip().lower()
        if stem:
            self.by_stem.setdefault(stem, icon)
        if wm_class:
            self.by_wm_class.setdefault(wm_class.strip().lower(), icon)
        if name:
            self.by_name.setdefault(sanitize_field(name).lower(), icon)

    def resolve(self, window_class: Any, title: Any) -> str:
        candidates: list[str] = []
        raw_class = "" if window_class is None else str(window_class).strip()
        lowered = raw_class.lower()
        normalized = lowered.replace("_", "-")
        variants = [lowered, normalized]
        if "." in normalized and not normalized.endswith((".exe", ".desktop")):
            last = normalized.rsplit(".", 1)[-1]
            variants.extend([last, last.replace("_", "-")])
        for variant in variants:
            if not variant:
                continue
            for mapping in (self.by_wm_class, self.by_stem):
                icon = mapping.get(variant)
                if icon:
                    candidates.append(icon)
        cleaned_title = sanitize_field(title).lower()
        if cleaned_title:
            icon = self.by_name.get(cleaned_title)
            if icon:
                candidates.append(icon)
        candidates.append(ICON_FALLBACK)
        unique: list[str] = []
        for candidate in candidates:
            if candidate and candidate not in unique:
                unique.append(candidate)
        return ",".join(unique)


def build_icon_index(directories: list[Path]) -> IconIndex:
    index = IconIndex()
    for directory in directories:
        try:
            desktop_files = sorted(directory.glob("*.desktop"))
        except OSError:
            continue
        for path in desktop_files:
            index.add_desktop_file(path)
    return index


@dataclass(frozen=True)
class WindowEntry:
    address: str
    workspace: str
    display_workspace: str
    title: str
    icon: str
    sort_key: tuple[int, int, str]


def workspace_info(client: dict[str, Any]) -> tuple[str, int | None, bool]:
    workspace = client.get("workspace")
    if not isinstance(workspace, dict):
        workspace = {}
    name = sanitize_field(workspace.get("name") or workspace.get("id"))
    workspace_id = workspace.get("id")
    if not isinstance(workspace_id, int):
        workspace_id = None
    special = name.startswith("special") or (
        workspace_id is not None and workspace_id < 0
    )
    return name, workspace_id, special


def collect_windows(
    clients: list[dict[str, Any]],
    active_address: str | None,
    icons: IconIndex,
) -> list[WindowEntry]:
    entries: list[WindowEntry] = []
    for client in clients:
        if client.get("monitor") == -1:
            continue
        address = client.get("address")
        if not isinstance(address, str) or not address:
            continue
        workspace, workspace_id, special = workspace_info(client)
        display_workspace = (
            f"{workspace} [focused]" if address == active_address else workspace
        )
        title = sanitize_field(client.get("title"))
        if not title:
            title = sanitize_field(client.get("class")) or "(untitled)"
        window_class = client.get("class") or client.get("initialClass")
        icon = icons.resolve(window_class, title)
        if special:
            sort_key = (1, 0, workspace)
        else:
            sort_key = (
                0,
                workspace_id if workspace_id is not None else 1 << 30,
                workspace,
            )
        entries.append(
            WindowEntry(
                address=address,
                workspace=workspace,
                display_workspace=display_workspace,
                title=title,
                icon=icon,
                sort_key=sort_key,
            )
        )
    entries.sort(key=lambda entry: entry.sort_key)
    return entries


def build_fuzzel_input(entries: list[WindowEntry]) -> str:
    return "".join(
        f"{entry.address}\t{entry.workspace}\t{entry.display_workspace}\t"
        f"{entry.title}\0icon\x1f{entry.icon}\n"
        for entry in entries
    )


def choose_window(entries: list[WindowEntry]) -> str | None:
    try:
        result = subprocess.run(
            list(FUZZEL_ARGS),
            input=build_fuzzel_input(entries),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            check=False,
        )
    except OSError as exc:
        raise RuntimeError(f"fuzzel failed: {exc}") from exc
    if result.returncode != 0:
        return None
    selected = result.stdout.split("\0", 1)[0].strip()
    return selected or None


def run_hyprctl_json(command: str) -> Any:
    try:
        result = subprocess.run(
            ["hyprctl", "-j", command],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=HYPRCTL_TIMEOUT,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise RuntimeError(f"hyprctl {command} failed: {exc}") from exc
    if result.returncode != 0:
        raise RuntimeError(
            result.stderr.strip()
            or f"hyprctl {command} exited with {result.returncode}"
        )
    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        raise RuntimeError(f"hyprctl {command} returned invalid JSON") from exc


def dispatch(expression: str) -> None:
    try:
        result = subprocess.run(
            ["hyprctl", "dispatch", expression],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=HYPRCTL_TIMEOUT,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise RuntimeError(f"hyprctl dispatch failed: {exc}") from exc
    if result.returncode != 0:
        raise RuntimeError(
            result.stderr.strip() or f"hyprctl dispatch exited with {result.returncode}"
        )


def focus_expression(address: str) -> str:
    return f'hl.dsp.focus({{ window = "address:{address}" }})'


def focus_window(
    selected: dict[str, Any],
    clients: list[dict[str, Any]],
    dispatch_fn: Any = dispatch,
) -> None:
    address = selected.get("address")
    if not isinstance(address, str) or not address:
        raise RuntimeError("selected window has no address")
    workspace_name, _, _ = workspace_info(selected)
    fullscreen_addresses = [
        client.get("address")
        for client in clients
        if isinstance(client.get("address"), str)
        and client.get("address")
        and client.get("fullscreen", 0)
        and workspace_info(client)[0] == workspace_name
    ]
    fullscreen_address = next(
        (item for item in fullscreen_addresses if item != address), None
    )
    if fullscreen_address is not None:
        dispatch_fn(focus_expression(fullscreen_address))
        dispatch_fn('hl.dsp.window.fullscreen({ action = "disable" })')
    dispatch_fn(focus_expression(address))


def main() -> int:
    try:
        clients_data = run_hyprctl_json("clients")
        active_data = run_hyprctl_json("activewindow")
    except RuntimeError as exc:
        print(f"switch-window: {exc}", file=sys.stderr)
        return 1
    if not isinstance(clients_data, list):
        print("switch-window: hyprctl clients returned invalid data", file=sys.stderr)
        return 1
    clients = [client for client in clients_data if isinstance(client, dict)]
    active_address = (
        active_data.get("address") if isinstance(active_data, dict) else None
    )
    icons = build_icon_index(application_dirs())
    entries = collect_windows(clients, active_address, icons)
    if not entries:
        return 0
    try:
        selected_address = choose_window(entries)
    except RuntimeError as exc:
        print(f"switch-window: {exc}", file=sys.stderr)
        return 1
    if selected_address is None:
        return 0
    selected = next(
        (client for client in clients if client.get("address") == selected_address),
        None,
    )
    if selected is None:
        return 0
    try:
        focus_window(selected, clients)
    except RuntimeError as exc:
        print(f"switch-window: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
