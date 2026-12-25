# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the timer Waybar helper."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_local" / "bin" / "executable_timerctl"


class TimerWaybarTests(unittest.TestCase):
    def run_waybar(
        self, *, offset: int | None = None, label: str = "Tea"
    ) -> dict[str, object]:
        if shutil.which("jq") is None:
            self.skipTest("jq is required")
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            state_dir = base / "state"
            state_dir.mkdir()
            if offset is not None:
                now = int(time.time())
                (state_dir / "state").write_text(
                    f"id=test\n"
                    f"deadline={now + offset}\n"
                    f"duration={offset}\n"
                    f"label={label}\n",
                    encoding="utf-8",
                )
            env = os.environ.copy()
            env["TIMERCTL_STATE_DIR"] = str(state_dir)
            result = subprocess.run(
                ["/bin/sh", str(SCRIPT), "--waybar"],
                check=True,
                capture_output=True,
                text=True,
                env=env,
            )
        return json.loads(result.stdout)

    def test_idle_payload(self) -> None:
        self.assertEqual(
            self.run_waybar(),
            {"text": "", "tooltip": "", "class": "idle"},
        )

    def test_running_tooltip_uses_pango_and_escapes_label(self) -> None:
        payload = self.run_waybar(offset=3600, label="Tea & <Break>")
        self.assertTrue(str(payload["text"]).startswith("󰔛 "))
        self.assertEqual(payload["class"], "running")
        tooltip = str(payload["tooltip"])
        self.assertIn(
            '<b>Tea &amp; &lt;Break&gt;</b> <span foreground="#b8bb26">running</span>',
            tooltip,
        )
        self.assertIn('<span foreground="#83a598">Ends at:</span> ', tooltip)

    def test_warning_and_critical_status_colors(self) -> None:
        warning = self.run_waybar(offset=30, label="Soon")
        self.assertEqual(warning["class"], "warning")
        self.assertIn(
            '<span foreground="#fabd2f">warning</span>',
            str(warning["tooltip"]),
        )
        critical = self.run_waybar(offset=5, label="Now")
        self.assertEqual(critical["class"], "critical")
        self.assertIn(
            '<span foreground="#fb4934">critical</span>',
            str(critical["tooltip"]),
        )


if __name__ == "__main__":
    unittest.main()
