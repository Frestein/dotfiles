#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Report filesystem usage as a Waybar custom-module JSON payload."""

from __future__ import annotations

import argparse
import json
import math
import os
import sys

WARNING_THRESHOLD = 70
CRITICAL_THRESHOLD = 90


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--path", required=True, help="Mount point to inspect")
    parser.add_argument("--label", required=True, help="Short label shown on the bar")
    parser.add_argument("--name", required=True, help="Tooltip filesystem name")
    return parser.parse_args()


def emit(payload: dict[str, str]) -> None:
    sys.stdout.write(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n"
    )


def format_size(value: float) -> str:
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if value < 1024 or unit == "TiB":
            if unit == "B":
                return f"{value:.0f} {unit}"
            return f"{value:.1f} {unit}"
        value /= 1024
    raise AssertionError("unreachable")


def load_usage(path: str) -> tuple[float, float, float, int] | None:
    stats = os.statvfs(path)
    block_size = stats.f_frsize or stats.f_bsize
    total = stats.f_blocks * block_size
    used = (stats.f_blocks - stats.f_bfree) * block_size
    available = stats.f_bavail * block_size
    usable = used + available
    if total <= 0 or usable <= 0:
        return None
    percentage = math.ceil(used * 100 / usable)
    return total, used, available, min(100, max(0, percentage))


def main() -> int:
    args = parse_args()
    try:
        usage = load_usage(args.path)
    except OSError:
        usage = None
    if usage is None:
        emit({"text": "", "tooltip": f"{args.name}: unavailable"})
        return 0
    total, used, available, percentage = usage
    if percentage >= CRITICAL_THRESHOLD:
        state = "critical"
    elif percentage >= WARNING_THRESHOLD:
        state = "warning"
    else:
        state = "normal"
    emit(
        {
            "text": f"{percentage}% {args.label}",
            "tooltip": (
                f"{args.name}: {format_size(used)}/{format_size(total)} "
                f"({format_size(available)} free)"
            ),
            "class": state,
        }
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
