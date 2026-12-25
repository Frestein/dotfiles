# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the Waybar chezmoi status helper."""

import contextlib
import html
import importlib.util
import io
import json
import os
import re
import signal
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = (
    REPO_ROOT
    / "home"
    / "dot_config"
    / "waybar"
    / "scripts"
    / "executable_chezmoi-status.py"
)
spec = importlib.util.spec_from_file_location("waybar_chezmoi_status", SCRIPT)
if spec is None or spec.loader is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
chezmoi_status = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = chezmoi_status
spec.loader.exec_module(chezmoi_status)

STATUS_FIXTURE = """ M .config/modified
MM .config/attention
 A .config/new file
 D .config/deleted
 R .chezmoiscripts/run_onchange_example.sh
"""


def plain_tooltip(payload: dict[str, str]) -> str:
    text = re.sub(r"<[^>]+>", "", payload["tooltip"]).replace("\r", "\n")
    return html.unescape(text)


class StateDirTests(unittest.TestCase):
    def test_state_dir_override(self) -> None:
        with mock.patch.dict(
            os.environ, {"WAYBAR_CHEZMOI_STATE_DIR": "~/custom-state"}
        ):
            self.assertEqual(
                chezmoi_status.default_state_dir(), Path.home() / "custom-state"
            )


class ParseStatusTests(unittest.TestCase):
    def test_empty_output_has_no_entries(self) -> None:
        self.assertEqual(chezmoi_status.parse_status(""), [])

    def test_paths_with_spaces_are_preserved(self) -> None:
        entries = chezmoi_status.parse_status(" M .config/path with spaces\n")
        self.assertEqual(
            entries,
            [chezmoi_status.Entry(status=" M", path=".config/path with spaces")],
        )

    def test_malformed_line_is_rejected(self) -> None:
        with self.assertRaises(ValueError):
            chezmoi_status.parse_status("not a status line\n")

    def test_unknown_status_code_is_rejected(self) -> None:
        with self.assertRaises(ValueError):
            chezmoi_status.parse_status("XY .config/file\n")


class PayloadTests(unittest.TestCase):
    def test_summary_counts_apply_actions_and_local_changes(self) -> None:
        entries = chezmoi_status.parse_status(STATUS_FIXTURE)
        self.assertEqual(
            chezmoi_status.summarize(entries),
            chezmoi_status.Summary(
                total=5,
                files=4,
                modified=2,
                added=1,
                deleted=1,
                scripts=1,
                other=0,
                attention=1,
                mm=1,
            ),
        )

    def test_pending_payload_contains_counts_and_paths(self) -> None:
        entries = chezmoi_status.parse_status(STATUS_FIXTURE)
        payload = chezmoi_status.build_payload(
            entries, checked_at="2026-12-06 12:00:00"
        )
        self.assertEqual(payload["text"], "5")
        self.assertEqual(payload["class"], "attention")
        self.assertIn(
            '<span foreground="#fe8019">5 pending changes</span>',
            payload["tooltip"],
        )
        self.assertIn(
            '<span foreground="#83a598">Files:</span> 4',
            payload["tooltip"],
        )
        self.assertIn(
            '<b><span foreground="#fabd2f">M</span></b> .config/modified',
            payload["tooltip"],
        )
        plain = plain_tooltip(payload)
        self.assertIn("Modified (M): 2", plain)
        self.assertIn("Scripts (R): 1", plain)
        self.assertIn("Needs attention (MM): 1", plain)
        self.assertIn(".config/new file", plain)
        self.assertIn("Last successful check: 2026-12-06 12:00:00", plain)

    def test_clean_payload_hides_text(self) -> None:
        payload = chezmoi_status.build_payload([], checked_at="2026-12-06 12:00:00")
        self.assertEqual(payload["text"], "")
        self.assertEqual(payload["class"], "clean")
        self.assertIn(
            '<span foreground="#b8bb26">synchronized</span>',
            payload["tooltip"],
        )
        self.assertIn("Chezmoi synchronized", plain_tooltip(payload))

    def test_pending_class_is_used_without_local_changes(self) -> None:
        entries = chezmoi_status.parse_status(" M .config/modified\n")
        payload = chezmoi_status.build_payload(
            entries, checked_at="2026-12-06 12:00:00"
        )
        self.assertEqual(payload["class"], "pending")

    def test_tooltip_escapes_markup(self) -> None:
        entries = chezmoi_status.parse_status(" M .config/a&b<c>\n")
        payload = chezmoi_status.build_payload(
            entries, checked_at="2026-12-06 12:00:00"
        )
        self.assertIn(".config/a&amp;b&lt;c&gt;", payload["tooltip"])
        self.assertNotIn(".config/a&b<c>", payload["tooltip"])

    def test_tooltip_limits_long_path_lists(self) -> None:
        output = "".join(f" M .config/file-{index}\n" for index in range(25))
        entries = chezmoi_status.parse_status(output)
        payload = chezmoi_status.build_payload(
            entries, checked_at="2026-12-06 12:00:00"
        )
        self.assertIn(".config/file-19", payload["tooltip"])
        self.assertNotIn(".config/file-20", payload["tooltip"])
        self.assertIn("… and 5 more", payload["tooltip"])


class CacheTests(unittest.TestCase):
    def test_cache_round_trip(self) -> None:
        payload = {"text": "2", "tooltip": "cached", "class": "pending"}
        with tempfile.TemporaryDirectory() as directory:
            cache_path = Path(directory) / "cache.json"
            with mock.patch.object(chezmoi_status, "CACHE_PATH", cache_path):
                chezmoi_status.write_cache(payload, checked_at="2026-12-06 12:00:00")
                self.assertEqual(
                    chezmoi_status.read_cache(),
                    chezmoi_status.CachedStatus(
                        payload=payload,
                        checked_at="2026-12-06 12:00:00",
                    ),
                )

    def test_missing_cache_returns_none(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            cache_path = Path(directory) / "missing.json"
            with mock.patch.object(chezmoi_status, "CACHE_PATH", cache_path):
                self.assertIsNone(chezmoi_status.read_cache())


class MainTests(unittest.TestCase):
    def run_main(self) -> dict[str, str]:
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            result = chezmoi_status.main()
        self.assertEqual(result, 0)
        return json.loads(stdout.getvalue())

    def test_busy_lock_uses_cached_payload(self) -> None:
        payload = {"text": "2", "tooltip": "cached", "class": "pending"}
        with tempfile.TemporaryDirectory() as directory:
            cache_path = Path(directory) / "cache.json"
            with (
                mock.patch.object(chezmoi_status, "CACHE_PATH", cache_path),
                mock.patch.object(chezmoi_status, "acquire_lock", return_value=None),
            ):
                chezmoi_status.write_cache(payload, checked_at="2026-12-06 12:00:00")
                self.assertEqual(self.run_main(), payload)

    def test_busy_lock_without_cache_shows_checking(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            cache_path = Path(directory) / "missing.json"
            with (
                mock.patch.object(chezmoi_status, "CACHE_PATH", cache_path),
                mock.patch.object(chezmoi_status, "acquire_lock", return_value=None),
            ):
                payload = self.run_main()
        self.assertEqual(payload["text"], "…")
        self.assertEqual(payload["class"], "checking")

    def test_status_error_uses_error_class_and_last_success(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            cache_path = Path(directory) / "cache.json"
            with (
                mock.patch.object(chezmoi_status, "CACHE_PATH", cache_path),
                mock.patch.object(
                    chezmoi_status, "acquire_lock", return_value=io.StringIO()
                ),
                mock.patch.object(
                    chezmoi_status,
                    "run_status",
                    side_effect=chezmoi_status.StatusError("status failed"),
                ),
            ):
                chezmoi_status.write_cache(
                    {"text": "1", "tooltip": "old", "class": "pending"},
                    checked_at="2026-12-06 12:00:00",
                )
                payload = self.run_main()
        self.assertEqual(payload["text"], "!")
        self.assertEqual(payload["class"], "error")
        self.assertIn("status failed", payload["tooltip"])
        self.assertIn(
            "Last successful check: 2026-12-06 12:00:00",
            plain_tooltip(payload),
        )

    def test_success_writes_cache(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            cache_path = Path(directory) / "cache.json"
            with (
                mock.patch.object(chezmoi_status, "CACHE_PATH", cache_path),
                mock.patch.object(
                    chezmoi_status, "acquire_lock", return_value=io.StringIO()
                ),
                mock.patch.object(
                    chezmoi_status, "run_status", return_value=STATUS_FIXTURE
                ),
            ):
                payload = self.run_main()
                cached = chezmoi_status.read_cache()
        self.assertEqual(payload["text"], "5")
        self.assertIsNotNone(cached)
        self.assertEqual(cached.payload, payload)


class RunStatusTests(unittest.TestCase):
    def test_timeout_terminates_process_group(self) -> None:
        process = mock.Mock()
        process.pid = 12345
        process.communicate.side_effect = [
            subprocess.TimeoutExpired(cmd="chezmoi", timeout=30),
            ("", ""),
        ]
        with (
            mock.patch.object(chezmoi_status.subprocess, "Popen", return_value=process),
            mock.patch.object(chezmoi_status.os, "killpg") as killpg,
            self.assertRaisesRegex(chezmoi_status.StatusError, "timed out"),
        ):
            chezmoi_status.run_status()
        killpg.assert_called_once_with(12345, signal.SIGTERM)

    def test_nonzero_exit_does_not_expose_stderr(self) -> None:
        process = mock.Mock()
        process.communicate.return_value = ("", "sensitive details")
        process.returncode = 1
        with (
            mock.patch.object(chezmoi_status.subprocess, "Popen", return_value=process),
            self.assertRaises(chezmoi_status.StatusError) as raised,
        ):
            chezmoi_status.run_status()
        self.assertEqual(str(raised.exception), "chezmoi status exited with code 1")
        self.assertNotIn("sensitive details", str(raised.exception))

    def test_missing_executable_is_an_error(self) -> None:
        with (
            mock.patch.object(
                chezmoi_status.subprocess,
                "Popen",
                side_effect=FileNotFoundError,
            ),
            self.assertRaisesRegex(chezmoi_status.StatusError, "executable not found"),
        ):
            chezmoi_status.run_status()


if __name__ == "__main__":
    unittest.main()
