#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Report network status and speed for Waybar as a JSON payload."""

from __future__ import annotations

import argparse
import fcntl
import html
import json
import os
import subprocess
import sys
import time
from pathlib import Path

SPEED_THRESHOLD = 2 * 1024 * 1024
CACHE_MAX_AGE = 1.0
SYSFS_NET = Path("/sys/class/net")
PROC_ROUTE = Path("/proc/net/route")
PROC_WIRELESS = Path("/proc/net/wireless")
STATE_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/waybar-{os.getuid()}")
CACHE_FILE = STATE_DIR / "waybar-network-status.json"
CACHE_LOCK = STATE_DIR / "waybar-network-status.lock"
ICONS = {
    "ethernet": "󰈀",
    "wifi": "󰖩",
    "linked": "󰩩",
    "disconnected": "󱖣",
}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--hover",
        action="store_true",
        help="Emit only the value to reveal on hover",
    )
    return parser.parse_args()


def emit(payload: dict[str, object]) -> None:
    sys.stdout.write(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n"
    )


def read_default_interface() -> str | None:
    try:
        lines = PROC_ROUTE.read_text(encoding="utf-8").splitlines()
    except OSError:
        return None
    candidates: list[tuple[int, str]] = []
    for line in lines[1:]:
        fields = line.split()
        if len(fields) < 8 or fields[1] != "00000000":
            continue
        try:
            candidates.append((int(fields[6]), fields[0]))
        except ValueError:
            candidates.append((0, fields[0]))
    if candidates:
        candidates.sort(key=lambda item: item[0])
        return candidates[0][1]
    try:
        interfaces = sorted(SYSFS_NET.iterdir())
    except OSError:
        return None
    for directory in interfaces:
        if directory.name == "lo":
            continue
        try:
            state = (directory / "operstate").read_text(encoding="utf-8").strip()
        except OSError:
            continue
        if state == "up":
            return directory.name
    return None


def is_wireless(interface: str) -> bool:
    return (SYSFS_NET / interface / "wireless").exists()


def is_up(interface: str) -> bool:
    try:
        carrier = (SYSFS_NET / interface / "carrier").read_text(encoding="utf-8")
        if carrier.strip() in ("0", "1"):
            return carrier.strip() == "1"
    except OSError:
        pass
    try:
        return (SYSFS_NET / interface / "operstate").read_text(
            encoding="utf-8"
        ).strip() == "up"
    except OSError:
        return False


def read_ip(interface: str) -> str | None:
    try:
        result = subprocess.run(
            ["ip", "-4", "-o", "addr", "show", "dev", interface, "scope", "global"],
            capture_output=True,
            text=True,
            timeout=1,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    for line in result.stdout.splitlines():
        fields = line.split()
        if "inet" in fields:
            index = fields.index("inet")
            if index + 1 < len(fields):
                return fields[index + 1].split("/")[0]
    return None


def read_essid(interface: str) -> str | None:
    try:
        result = subprocess.run(
            ["iwgetid", "-r", interface],
            capture_output=True,
            text=True,
            timeout=1,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    essid = result.stdout.strip()
    return essid or None


def read_signal(interface: str) -> int | None:
    try:
        lines = PROC_WIRELESS.read_text(encoding="utf-8").splitlines()
    except OSError:
        return None
    for line in lines[2:]:
        if not line.strip().startswith(interface + ":"):
            continue
        values = line.split(":", 1)[1].split()
        if len(values) < 2:
            return None
        try:
            quality = min(70.0, float(values[1].rstrip(".")))
        except ValueError:
            return None
        return round(quality * 100 / 70)
    return None


def read_counters(interface: str) -> tuple[int, int] | None:
    try:
        base = SYSFS_NET / interface / "statistics"
        rx = int((base / "rx_bytes").read_text(encoding="utf-8").strip())
        tx = int((base / "tx_bytes").read_text(encoding="utf-8").strip())
    except (OSError, ValueError):
        return None
    return rx, tx


def collect_status(previous: dict[str, object] | None, now: float) -> dict[str, object]:
    interface = read_default_interface()
    if interface is None:
        return {
            "time": now,
            "interface": None,
            "state": "disconnected",
            "ip": None,
            "essid": None,
            "signal": None,
            "rx": None,
            "tx": None,
            "down": 0.0,
            "up": 0.0,
        }
    status: dict[str, object] = {
        "time": now,
        "interface": interface,
        "state": "disconnected",
        "ip": None,
        "essid": None,
        "signal": None,
        "rx": None,
        "tx": None,
        "down": 0.0,
        "up": 0.0,
    }
    if not is_up(interface):
        return status
    ip = read_ip(interface)
    wireless = is_wireless(interface)
    essid = read_essid(interface) if wireless else None
    signal = read_signal(interface) if wireless else None
    state = "linked" if ip is None else ("wifi" if wireless else "ethernet")
    status.update({"state": state, "ip": ip, "essid": essid, "signal": signal})
    if state not in ("ethernet", "wifi"):
        return status
    counters = read_counters(interface)
    if counters is None:
        return status
    rx, tx = counters
    down = 0.0
    up = 0.0
    if (
        previous is not None
        and previous.get("interface") == interface
        and isinstance(previous.get("time"), (int, float))
        and isinstance(previous.get("rx"), (int, float))
        and isinstance(previous.get("tx"), (int, float))
    ):
        elapsed = now - float(previous["time"])
        if elapsed > 0:
            down = max(0.0, (rx - float(previous["rx"])) / elapsed)
            up = max(0.0, (tx - float(previous["tx"])) / elapsed)
    status.update({"rx": rx, "tx": tx, "down": down, "up": up})
    return status


def read_cached_status() -> dict[str, object] | None:
    try:
        loaded = json.loads(CACHE_FILE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if (
        isinstance(loaded, dict)
        and loaded.get("state") in ICONS
        and isinstance(loaded.get("time"), (int, float))
    ):
        return loaded
    return None


def read_status() -> dict[str, object]:
    now = time.monotonic()
    try:
        STATE_DIR.mkdir(parents=True, exist_ok=True)
        with CACHE_LOCK.open("w", encoding="utf-8") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            cached = read_cached_status()
            if cached is not None and now - float(cached["time"]) < CACHE_MAX_AGE:
                return cached
            status = collect_status(cached, now)
            temporary = CACHE_FILE.with_suffix(".tmp")
            temporary.write_text(json.dumps(status), encoding="utf-8")
            temporary.replace(CACHE_FILE)
            return status
    except OSError:
        return collect_status(None, now)


def format_speed(value: float) -> str:
    units = ("B/s", "KiB/s", "MiB/s", "GiB/s")
    for unit in units:
        if value < 1024 or unit == units[-1]:
            if unit == units[0]:
                return f"{value:.0f} {unit}"
            return f"{value:.1f} {unit}"
        value /= 1024
    raise AssertionError("unreachable")


def string_field(status: dict[str, object], key: str) -> str | None:
    value = status.get(key)
    return value if isinstance(value, str) else None


def number_field(status: dict[str, object], key: str) -> float:
    value = status.get(key)
    return float(value) if isinstance(value, (int, float)) else 0.0


def tooltip_markup(
    state: str,
    interface: str | None,
    ip: str | None,
    essid: str | None,
    signal: int | None,
    down: float,
    up: float,
) -> str:
    title = {
        "ethernet": "Ethernet",
        "wifi": "Wi-Fi",
        "linked": "Network",
        "disconnected": "Network",
    }[state]
    heading = f"<b>{title}</b>"
    if interface:
        heading += f" {html.escape(interface)}"
    lines = [heading]
    if essid:
        lines.append(f"<span foreground='#fabd2f'>ESSID:</span> {html.escape(essid)}")
    if signal is not None:
        lines.append(f"<span foreground='#fabd2f'>Signal:</span> {signal}%")
    if ip:
        lines.append(f"<span foreground='#83a598'>IP:</span> {html.escape(ip)}")
    if state in ("ethernet", "wifi"):
        lines.append(
            f"<span foreground='#b8bb26'>↓</span> {format_speed(down)}"
            f"  <span foreground='#fabd2f'>↑</span> {format_speed(up)}"
        )
    elif state == "linked":
        lines.append("No IP address")
    else:
        lines.append("Disconnected")
    return "\n".join(lines)


def main() -> int:
    args = parse_args()
    status = read_status()
    state = string_field(status, "state") or "disconnected"
    interface = string_field(status, "interface")
    ip = string_field(status, "ip")
    essid = string_field(status, "essid")
    signal_value = status.get("signal")
    signal = signal_value if isinstance(signal_value, int) else None
    down = number_field(status, "down")
    up = number_field(status, "up")
    connected = state in ("ethernet", "wifi")
    total = down + up
    tooltip = tooltip_markup(state, interface, ip, essid, signal, down, up)
    if args.hover:
        if connected:
            text = "" if total >= SPEED_THRESHOLD else format_speed(total)
        elif state == "linked":
            text = "No IP"
        else:
            text = "Disconnected"
    else:
        icon = ICONS[state]
        if connected and total >= SPEED_THRESHOLD:
            text = f"{format_speed(total)} {icon}"
        else:
            text = icon
    emit({"text": text, "tooltip": tooltip, "class": state})
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
