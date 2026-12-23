#!/usr/bin/env -S python3 -S
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Pick a Hyprland window with fuzzel and focus it."""

from __future__ import annotations

import json
import os
import subprocess
import sys
from collections.abc import Callable, Sequence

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


def sanitize_field(value: object) -> str:
    text = "" if value is None else str(value)
    return " ".join(
        text.replace("\t", " ").replace("\r", " ").replace("\n", " ").split()
    )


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


def parse_desktop_file(path: str | os.PathLike[str]) -> tuple[str, str, str] | None:
    name = ""
    wm_class = ""
    icon = ""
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
        icon = os.path.join(os.path.expanduser("~"), icon[2:])
    return name, wm_class, icon


class IconIndex:
    def __init__(self) -> None:
        self.by_wm_class: dict[str, str] = {}
        self.by_stem: dict[str, str] = {}
        self.by_name: dict[str, str] = {}

    def add_desktop_file(self, path: str | os.PathLike[str]) -> None:
        parsed = parse_desktop_file(path)
        if parsed is None:
            return
        name, wm_class, icon = parsed
        file_name = os.path.basename(path)
        stem = file_name.removesuffix(".desktop").strip().lower()
        if stem:
            self.by_stem.setdefault(stem, icon)
        if wm_class:
            self.by_wm_class.setdefault(wm_class.strip().lower(), icon)
        if name:
            self.by_name.setdefault(sanitize_field(name).lower(), icon)

    def resolve(self, window_class: object, title: object) -> str:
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


def build_icon_index(
    directories: Sequence[str | os.PathLike[str]],
) -> IconIndex:
    index = IconIndex()
    for directory in directories:
        try:
            with os.scandir(directory) as iterator:
                paths: list[str] = []
                for entry in iterator:
                    if not entry.name.endswith(".desktop"):
                        continue
                    try:
                        if entry.is_file():
                            paths.append(entry.path)
                    except OSError:
                        continue
                paths.sort()
        except OSError:
            continue
        for path in paths:
            index.add_desktop_file(path)
    return index


class WindowEntry:
    __slots__ = ("address", "display_workspace", "icon", "title", "workspace")

    def __init__(
        self,
        address: str,
        workspace: str,
        display_workspace: str,
        title: str,
        icon: str,
    ) -> None:
        self.address = address
        self.workspace = workspace
        self.display_workspace = display_workspace
        self.title = title
        self.icon = icon


def workspace_info(client: dict[str, object]) -> tuple[str, int | None, bool]:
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
    clients: list[dict[str, object]],
    active_address: str | None,
    icons: IconIndex,
) -> list[WindowEntry]:
    keyed: list[tuple[tuple[int, int, str], WindowEntry]] = []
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
        keyed.append(
            (
                sort_key,
                WindowEntry(
                    address=address,
                    workspace=workspace,
                    display_workspace=display_workspace,
                    title=title,
                    icon=icon,
                ),
            )
        )
    keyed.sort(key=lambda item: item[0])
    return [entry for _, entry in keyed]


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


def run_hyprctl_json_pair(commands: tuple[str, str]) -> tuple[object, object]:
    processes: list[tuple[str, subprocess.Popen[str]]] = []

    def cleanup() -> None:
        for _, process in processes:
            if process.poll() is None:
                process.kill()
        for _, process in processes:
            process.wait()

    try:
        for command in commands:
            processes.append(
                (
                    command,
                    subprocess.Popen(
                        ["hyprctl", "-j", command],
                        stdout=subprocess.PIPE,
                        stderr=subprocess.PIPE,
                        text=True,
                        encoding="utf-8",
                        errors="replace",
                    ),
                )
            )
    except OSError as exc:
        cleanup()
        raise RuntimeError(f"hyprctl failed: {exc}") from exc

    results: list[object] = []
    try:
        for command, process in processes:
            try:
                stdout, stderr = process.communicate(timeout=HYPRCTL_TIMEOUT)
            except subprocess.TimeoutExpired as exc:
                raise RuntimeError(f"hyprctl {command} timed out") from exc
            if process.returncode != 0:
                raise RuntimeError(
                    stderr.strip()
                    or f"hyprctl {command} exited with {process.returncode}"
                )
            try:
                results.append(json.loads(stdout))
            except json.JSONDecodeError as exc:
                raise RuntimeError(f"hyprctl {command} returned invalid JSON") from exc
    except RuntimeError:
        cleanup()
        raise
    return results[0], results[1]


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
    selected: dict[str, object],
    clients: list[dict[str, object]],
    dispatch_fn: Callable[[str], None] | None = None,
) -> None:
    dispatch_expression = dispatch if dispatch_fn is None else dispatch_fn
    address = selected.get("address")
    if not isinstance(address, str) or not address:
        raise RuntimeError("selected window has no address")
    workspace_name, _, _ = workspace_info(selected)
    fullscreen_addresses: list[str] = []
    for client in clients:
        candidate = client.get("address")
        if (
            isinstance(candidate, str)
            and candidate
            and client.get("fullscreen", 0)
            and workspace_info(client)[0] == workspace_name
        ):
            fullscreen_addresses.append(candidate)
    fullscreen_address = next(
        (item for item in fullscreen_addresses if item != address), None
    )
    if fullscreen_address is not None:
        dispatch_expression(focus_expression(fullscreen_address))
        dispatch_expression('hl.dsp.window.fullscreen({ action = "disable" })')
    dispatch_expression(focus_expression(address))


def main() -> int:
    try:
        clients_data, active_data = run_hyprctl_json_pair(("clients", "activewindow"))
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
