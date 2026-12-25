# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the JamesDSP Waybar helper."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_local" / "bin" / "executable_jamesdspctl"


class JamesDspWaybarTests(unittest.TestCase):
    def run_waybar(
        self,
        master_enable: str,
        *,
        preset: str | None = "Rock",
        jamesdsp_binary: bool = True,
    ) -> dict[str, object]:
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            fake_bin = base / "bin"
            fake_bin.mkdir()
            if jamesdsp_binary:
                fake_jamesdsp = fake_bin / "jamesdsp"
                fake_jamesdsp.write_text(
                    "#!/bin/sh\n"
                    'if [ "$1" = "--get" ] && [ "$2" = "master_enable" ]; then\n'
                    '  if [ "$FAKE_ENABLE" = "fail" ]; then exit 1; fi\n'
                    '  printf "%s\\n" "$FAKE_ENABLE"\n'
                    "  exit 0\n"
                    "fi\n"
                    "exit 1\n",
                    encoding="utf-8",
                )
                fake_jamesdsp.chmod(0o755)
                env_path = f"{fake_bin}:{os.environ['PATH']}"
            else:
                jq = shutil.which("jq")
                if jq is None:
                    self.skipTest("jq is required")
                (fake_bin / "jq").symlink_to(jq)
                env_path = str(fake_bin)
            state_dir = base / "state" / "jamesdsp"
            state_dir.mkdir(parents=True)
            if preset is not None:
                (state_dir / "preset").write_text(preset, encoding="utf-8")
            env = os.environ.copy()
            env.update(
                {
                    "PATH": env_path,
                    "XDG_STATE_HOME": str(base / "state"),
                    "FAKE_ENABLE": master_enable,
                }
            )
            result = subprocess.run(
                ["/bin/sh", str(SCRIPT), "--waybar"],
                check=True,
                capture_output=True,
                text=True,
                env=env,
            )
        return json.loads(result.stdout)

    def test_active_tooltip_escapes_preset_and_uses_markup(self) -> None:
        payload = self.run_waybar("true", preset="Rock & <Roll>")
        self.assertEqual(payload["text"], "Rock & <Roll>")
        self.assertEqual(payload["class"], "active")
        tooltip = str(payload["tooltip"])
        self.assertIn(
            '<b>JamesDSP</b> <span foreground="#b8bb26">active</span>', tooltip
        )
        self.assertIn("Preset:</span> Rock &amp; &lt;Roll&gt;", tooltip)
        self.assertNotIn("Bypass:", tooltip)

    def test_bypass_state(self) -> None:
        payload = self.run_waybar("false")
        self.assertEqual(payload["class"], "bypass")
        tooltip = str(payload["tooltip"])
        self.assertIn('<span foreground="#fabd2f">bypass</span>', tooltip)
        self.assertNotIn("Bypass:", tooltip)

    def test_not_running(self) -> None:
        payload = self.run_waybar("fail")
        self.assertEqual(payload["text"], "off")
        self.assertEqual(payload["class"], "offline")
        self.assertIn(
            '<span foreground="#fb4934">not running</span>',
            str(payload["tooltip"]),
        )

    def test_not_found(self) -> None:
        payload = self.run_waybar("true", jamesdsp_binary=False)
        self.assertEqual(payload["text"], "off")
        self.assertEqual(payload["class"], "offline")
        self.assertIn(
            '<span foreground="#fb4934">not found</span>',
            str(payload["tooltip"]),
        )


if __name__ == "__main__":
    unittest.main()
