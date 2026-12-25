#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Report the worst thermal state for the Waybar temperature icon."""

from __future__ import annotations

import json
import sys
from pathlib import Path

HWMON_ROOT = Path("/sys/class/hwmon")
SENSORS = (
    ("coretemp", "temp1_input", 65, 72),
    ("amdgpu", "temp1_input", 80, 86),
)
ICON = ""


def find_inputs(name: str, filename: str) -> list[Path]:
    try:
        directories = list(HWMON_ROOT.iterdir())
    except OSError:
        return []
    inputs = []
    for directory in directories:
        try:
            sensor_name = (directory / "name").read_text(encoding="utf-8").strip()
        except OSError:
            continue
        if name not in sensor_name:
            continue
        candidate = directory / filename
        if candidate.is_file():
            inputs.append(candidate)
    return inputs


def read_temperature(path: Path) -> int | None:
    try:
        value = int(path.read_text(encoding="utf-8").strip())
    except (OSError, ValueError):
        return None
    return (value + 500) // 1000


def worst_state() -> str:
    severity = 0
    for name, filename, warning, critical in SENSORS:
        for path in find_inputs(name, filename):
            temperature = read_temperature(path)
            if temperature is None:
                continue
            if temperature >= critical:
                severity = max(severity, 2)
            elif temperature >= warning:
                severity = max(severity, 1)
    if severity == 2:
        return "critical"
    if severity == 1:
        return "warning"
    return "normal"


def main() -> int:
    payload = {"text": ICON, "class": worst_state()}
    sys.stdout.write(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
