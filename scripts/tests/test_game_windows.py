# SPDX-FileCopyrightText: 2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for moving game windows to game-named workspaces."""

import importlib.machinery
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS_DIR = REPO_ROOT / "home" / "dot_config" / "hypr" / "scripts"
SCRIPT = SCRIPTS_DIR / "executable_game-audio-focus.py"
sys.path.insert(0, str(SCRIPTS_DIR))
loader = importlib.machinery.SourceFileLoader("game_audio_focus", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
audio = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = audio
loader.exec_module(audio)


def write_proc(root: Path, pid: int, environ: bytes = b"") -> None:
    directory = root / str(pid)
    directory.mkdir(parents=True)
    fields = ["S", "1", *(["0"] * 17), str(pid)]
    (directory / "stat").write_text(
        f"{pid} (proc) " + " ".join(fields), encoding="utf-8"
    )
    (directory / "environ").write_bytes(environ)
    (directory / "cmdline").write_bytes(b"")


def client(
    address: str,
    pid: int,
    workspace_id: int,
    workspace_name: str,
    *,
    title: str = "",
    window_class: str = "",
    monitor: int = 0,
) -> dict[str, object]:
    return {
        "address": address,
        "pid": pid,
        "monitor": monitor,
        "title": title,
        "class": window_class,
        "workspace": {"id": workspace_id, "name": workspace_name},
    }


def resolver() -> audio.GameNameResolver:
    return audio.GameNameResolver(app_dirs=[], manifest_dirs=[])


class GameWindowMovesTests(unittest.TestCase):
    def test_moves_only_game_windows_not_already_on_their_workspace(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 200, b"FAUGUSID=game\0")
            write_proc(root, 300, b"PATH=/bin\0")
            detector = audio.GameDetector(str(root))
            clients = [
                client("0xgame-active", 200, 1, "1", title="War Thunder"),
                client("0xgame-background", 200, 2, "2", title="War Thunder"),
                client(
                    "0xgame-already-home",
                    200,
                    0,
                    "war-thunder",
                    title="War Thunder",
                ),
                client("0xnot-game", 300, 1, "1", title="Browser"),
                client(
                    "0xhidden",
                    200,
                    1,
                    "1",
                    title="War Thunder",
                    monitor=-1,
                ),
                {
                    "address": "0xno-pid",
                    "monitor": 0,
                    "workspace": {"id": 1, "name": "1"},
                },
            ]
            moves = audio.game_window_moves(clients, (1, "1"), detector, resolver())
            self.assertEqual(
                moves,
                [
                    ("0xgame-active", "war-thunder", True),
                    ("0xgame-background", "war-thunder", False),
                ],
            )

    def test_different_games_use_different_workspaces(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 200, b"FAUGUSID=first\0")
            write_proc(root, 201, b"FAUGUSID=second\0")
            detector = audio.GameDetector(str(root))
            clients = [
                client("0xfirst", 200, 1, "1", title="War Thunder"),
                client("0xsecond", 201, 1, "1", title="Disco Elysium"),
            ]
            moves = audio.game_window_moves(clients, (1, "1"), detector, resolver())
            self.assertEqual(
                moves,
                [
                    ("0xfirst", "war-thunder", True),
                    ("0xsecond", "disco-elysium", True),
                ],
            )

    def test_without_active_workspace_moves_silently(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 200, b"FAUGUSID=game\0")
            detector = audio.GameDetector(str(root))
            moves = audio.game_window_moves(
                [client("0xgame", 200, 1, "1", title="War Thunder")],
                None,
                detector,
                resolver(),
            )
            self.assertEqual(moves, [("0xgame", "war-thunder", False)])

    def test_move_expression_uses_follow_false_only_for_silent_moves(self) -> None:
        self.assertIn(
            'follow = false, window = "address:0xabc"',
            audio.move_window_expression("0xabc", "war-thunder", False),
        )
        expression = audio.move_window_expression("0xabc", "war-thunder", True)
        self.assertNotIn("follow", expression)
        self.assertIn('workspace = "war-thunder"', expression)
        self.assertIn('window = "address:0xabc"', expression)


class PlaceGameWindowsTests(unittest.TestCase):
    def test_dispatches_move_for_game_windows(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_proc(root, 200, b"FAUGUSID=game\0")
            daemon = audio.GameAudioFocus()
            daemon.game_detector = audio.GameDetector(str(root))
            daemon.game_names = resolver()
            responses = [
                [
                    client("0xgame", 200, 1, "1", title="War Thunder"),
                    client("0xother", 300, 1, "1", title="Browser"),
                ],
                {"workspace": {"id": 1, "name": "1"}},
            ]
            daemon.hyprctl_json = mock.Mock(side_effect=responses)
            daemon.run_command = mock.Mock(return_value=SimpleNamespace(returncode=0))
            daemon.place_game_windows()
            daemon.run_command.assert_called_once_with(
                [
                    "hyprctl",
                    "dispatch",
                    (
                        'hl.dsp.window.move({ workspace = "war-thunder", '
                        'window = "address:0xgame" })'
                    ),
                ]
            )


if __name__ == "__main__":
    unittest.main()
