# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the shared game process detector."""

import importlib.machinery
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = (
    REPO_ROOT / "home" / "dot_config" / "hypr" / "scripts" / "game" / "detection.py"
)
loader = importlib.machinery.SourceFileLoader("game_detection", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
detection = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = detection
loader.exec_module(detection)


def write_proc(
    root: Path,
    pid: int,
    *,
    ppid: int = 1,
    starttime: int = 1,
    comm: str = "proc",
    environ: bytes = b"",
    cmdline: bytes = b"",
) -> None:
    directory = root / str(pid)
    directory.mkdir(parents=True, exist_ok=True)
    fields = ["S", str(ppid), *(["0"] * 17), str(starttime)]
    (directory / "stat").write_text(
        f"{pid} ({comm}) " + " ".join(fields), encoding="utf-8"
    )
    (directory / "environ").write_bytes(environ)
    (directory / "cmdline").write_bytes(cmdline)


class ProcStatTests(unittest.TestCase):
    def test_parses_ppid_and_starttime_with_spaces_and_parens_in_comm(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 123, ppid=42, starttime=999, comm="a) b c")
            self.assertEqual(detection.read_proc_stat(123, str(root)), (42, 999))

    def test_missing_or_truncated_stat_returns_none(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.assertIsNone(detection.read_proc_stat(999, str(root)))
            directory = root / "5"
            directory.mkdir()
            (directory / "stat").write_text("5 (proc) S 1", encoding="utf-8")
            self.assertIsNone(detection.read_proc_stat(5, str(root)))


class MarkerTests(unittest.TestCase):
    def test_detects_steam_faugus_umu_and_nothing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 10, environ=b"SteamAppId=123\0")
            write_proc(root, 11, environ=b"FAUGUSID=game\0")
            write_proc(root, 12, environ=b"GAMEID=umu-123\0")
            write_proc(
                root,
                13,
                cmdline=b"/usr/bin/python3\0-m\0faugus.runner\0",
            )
            write_proc(root, 14, cmdline=b"/usr/bin/umu-run\0game\0")
            write_proc(root, 15, environ=b"PATH=/usr/bin\0")
            self.assertEqual(detection.game_marker_kind(10, str(root)), "steam")
            self.assertEqual(detection.game_marker_kind(11, str(root)), "faugus")
            self.assertEqual(detection.game_marker_kind(12, str(root)), "faugus")
            self.assertEqual(detection.game_marker_kind(13, str(root)), "faugus")
            self.assertEqual(detection.game_marker_kind(14, str(root)), "faugus")
            self.assertIsNone(detection.game_marker_kind(15, str(root)))
            self.assertEqual(detection.game_marker(10, str(root)), ("steam", "123"))
            self.assertEqual(detection.game_marker(11, str(root)), ("faugus", "game"))
            self.assertEqual(detection.game_marker(12, str(root)), ("faugus", "123"))
            self.assertEqual(detection.game_marker(13, str(root)), ("faugus", None))

    def test_steam_has_priority_over_faugus_marker(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 10, environ=b"FAUGUSID=game\0SteamGameId=99\0")
            self.assertEqual(detection.game_marker_kind(10, str(root)), "steam")


class GameGroupTests(unittest.TestCase):
    def test_steam_group_wins_over_ancestor_faugus(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 100, ppid=200, starttime=10)
            write_proc(root, 200, ppid=300, starttime=20, environ=b"FAUGUSID=x\0")
            write_proc(root, 300, ppid=1, starttime=30, environ=b"SteamAppId=1\0")
            detector = detection.GameDetector(str(root))
            self.assertEqual(detector.game_group(100), (300, 30))
            info = detector.game_info(100)
            self.assertEqual(info, ((300, 30), ("steam", "1")))

    def test_game_info_keeps_faugus_game_id(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 100, ppid=200, starttime=10)
            write_proc(root, 200, ppid=1, starttime=20, environ=b"FAUGUSID=my-game\0")
            detector = detection.GameDetector(str(root))
            self.assertEqual(
                detector.game_info(100),
                ((200, 20), ("faugus", "my-game")),
            )

    def test_faugus_group_is_highest_faugus_ancestor(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 100, ppid=200, starttime=10)
            write_proc(root, 200, ppid=300, starttime=20, environ=b"FAUGUSID=x\0")
            write_proc(root, 300, ppid=1, starttime=30)
            detector = detection.GameDetector(str(root))
            self.assertEqual(detector.game_group(100), (200, 20))

    def test_cmdline_marker_identifies_game_root(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(
                root,
                100,
                ppid=1,
                starttime=10,
                cmdline=b"python3\0-m\0faugus.runner\0",
            )
            detector = detection.GameDetector(str(root))
            self.assertEqual(detector.game_group(100), (100, 10))

    def test_non_game_process_returns_none(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 100, ppid=1, starttime=10, environ=b"PATH=/bin\0")
            detector = detection.GameDetector(str(root))
            self.assertIsNone(detector.game_group(100))

    def test_group_result_is_cached(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 100, ppid=1, starttime=10, environ=b"FAUGUSID=x\0")
            detector = detection.GameDetector(str(root))
            self.assertEqual(detector.game_group(100), (100, 10))
            write_proc(root, 100, ppid=1, starttime=10, environ=b"")
            self.assertEqual(detector.game_group(100), (100, 10))


if __name__ == "__main__":
    unittest.main()
