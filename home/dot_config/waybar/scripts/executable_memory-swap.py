#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Report swap usage for Waybar as JSON with a threshold class."""

from __future__ import annotations

import json
import sys
from pathlib import Path

MEMINFO = Path("/proc/meminfo")
WARNING_THRESHOLD = 75
CRITICAL_THRESHOLD = 90


def read_swap_percentage() -> int:
    try:
        lines = MEMINFO.read_text(encoding="utf-8").splitlines()
    except OSError:
        return 0
    values: dict[str, int] = {}
    for line in lines:
        key, _, rest = line.partition(":")
        if key in ("SwapTotal", "SwapFree"):
            try:
                values[key] = int(rest.split()[0])
            except (IndexError, ValueError):
                return 0
    total = values.get("SwapTotal", 0)
    free = values.get("SwapFree", 0)
    if total <= 0:
        return 0
    return max(0, min(100, (total - free) * 100 // total))


def main() -> int:
    percentage = read_swap_percentage()
    if percentage >= CRITICAL_THRESHOLD:
        state = "critical"
    elif percentage >= WARNING_THRESHOLD:
        state = "warning"
    else:
        state = "normal"
    payload = {
        "text": str(percentage),
        "class": state,
    }
    sys.stdout.write(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
