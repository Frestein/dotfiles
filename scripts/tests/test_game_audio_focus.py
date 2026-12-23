# SPDX-FileCopyrightText: 2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for stale mute recovery and volume state in game audio focus."""

import importlib.machinery
import importlib.util
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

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


class FakeKanata:
    def __init__(self) -> None:
        self.calls: list[tuple[str, object]] = []

    def sync_game_focus(self, is_game: bool) -> str | None:
        self.calls.append(("sync", is_game))
        return "game" if is_game else "base"

    def restore_base(self) -> str | None:
        self.calls.append(("restore", None))
        return "base"


class FakeAudio:
    def __init__(
        self,
        *,
        pid: int = 200,
        volumes: tuple[int, int] = (40000, 50000),
        muted: bool = False,
    ) -> None:
        self.pid = pid
        self.volumes = list(volumes)
        self.muted = muted
        self.calls: list[tuple[object, ...]] = []

    def stream(self) -> list[dict[str, object]]:
        return [
            {
                "index": 42,
                "mute": self.muted,
                "channel_map": "front-left,front-right",
                "properties": {"application.process.id": str(self.pid)},
                "volume": {
                    "front-left": {"value": self.volumes[0]},
                    "front-right": {"value": self.volumes[1]},
                },
            }
        ]

    def daemon(self, active_pid: int = 300) -> audio.GameAudioFocus:
        daemon = audio.GameAudioFocus()
        groups = {100: None, 200: (200, 1), 300: (200, 1)}
        daemon.game_detector = SimpleNamespace(game_group=lambda pid: groups.get(pid))
        daemon.kanata = FakeKanata()
        daemon.hyprctl_json = lambda command: {"pid": active_pid}
        daemon.pactl_streams = self.stream
        daemon.hardware_sink = lambda: (67, "hw")
        daemon.run_command = lambda args, env=None: SimpleNamespace(returncode=0)

        def set_mute(index: int, muted: bool) -> bool:
            self.calls.append(("mute", index, muted))
            self.muted = muted
            return True

        def set_volumes(index: int, volumes: list[int], level: float) -> bool:
            self.calls.append(("volume", index, tuple(volumes), round(level, 6)))
            self.volumes = [
                round(volume * max(0.0, min(1.0, level))) for volume in volumes
            ]
            return True

        daemon.set_stream_mute = set_mute
        daemon.set_stream_volumes = set_volumes
        self.calls = []
        return daemon


class StaleMuteTests(unittest.TestCase):
    def test_focused_new_stream_with_stale_zero_mute_gets_sound(self) -> None:
        fake = FakeAudio(volumes=(0, 0), muted=True)
        daemon = fake.daemon(active_pid=200)
        self.assertTrue(daemon.reconcile(now=0.0))
        self.assertFalse(fake.muted)
        self.assertEqual(daemon.states[42].volumes, [65536, 65536])
        daemon.advance_fades(1.0)
        self.assertEqual(fake.volumes, [65536, 65536])
        self.assertEqual(daemon.states, {})

    def test_unfocused_stale_zero_mute_restores_volume_and_focus_unmutes(self) -> None:
        fake = FakeAudio(volumes=(0, 0), muted=True)
        daemon = fake.daemon(active_pid=100)
        self.assertTrue(daemon.reconcile(now=0.0))
        self.assertTrue(fake.muted)
        self.assertEqual(fake.volumes, [65536, 65536])
        self.assertTrue(daemon.states[42].owned_mute)
        daemon.hyprctl_json = lambda command: {"pid": 200}
        self.assertTrue(daemon.reconcile(now=1.0))
        self.assertFalse(fake.muted)
        daemon.advance_fades(2.0)
        self.assertEqual(fake.volumes, [65536, 65536])
        self.assertEqual(daemon.states, {})

    def test_stale_mute_with_nonzero_volume_keeps_original_volume(self) -> None:
        fake = FakeAudio(volumes=(30000, 30000), muted=True)
        daemon = fake.daemon(active_pid=200)
        self.assertTrue(daemon.reconcile(now=0.0))
        self.assertFalse(fake.muted)
        self.assertEqual(daemon.states[42].volumes, [30000, 30000])
        daemon.advance_fades(1.0)
        self.assertEqual(fake.volumes, [30000, 30000])

    def test_manual_mute_of_known_stream_is_preserved(self) -> None:
        fake = FakeAudio()
        daemon = fake.daemon(active_pid=200)
        self.assertTrue(daemon.reconcile(now=0.0))
        fake.volumes = [40000, 50000]
        fake.muted = True
        fake.calls = []
        self.assertTrue(daemon.reconcile(now=1.0))
        self.assertTrue(fake.muted)
        self.assertEqual(daemon.states, {})
        self.assertEqual(fake.calls, [])


class FadeOutVolumeTests(unittest.TestCase):
    def test_fade_out_restores_original_volume_under_mute(self) -> None:
        fake = FakeAudio()
        daemon = fake.daemon(active_pid=200)
        self.assertTrue(daemon.reconcile(now=0.0))
        daemon.hyprctl_json = lambda command: {"pid": 100}
        self.assertTrue(daemon.reconcile(now=1.0))
        daemon.advance_fades(1.6)
        daemon.advance_fades(1.64)
        self.assertTrue(fake.muted)
        self.assertEqual(fake.volumes, [40000, 50000])
        self.assertTrue(daemon.states[42].owned_mute)
        self.assertEqual(daemon.states[42].level, 1.0)


class KanataSyncTests(unittest.TestCase):
    def test_reconcile_switches_layer_on_game_focus_changes(self) -> None:
        fake = FakeAudio()
        daemon = fake.daemon(active_pid=200)
        self.assertTrue(daemon.reconcile(now=0.0))
        self.assertEqual(daemon.kanata.calls, [("sync", True)])
        daemon.hyprctl_json = lambda command: {"pid": 100}
        self.assertTrue(daemon.reconcile(now=1.0))
        self.assertEqual(daemon.kanata.calls, [("sync", True), ("sync", False)])
        daemon.restore_kanata_base()
        self.assertEqual(
            daemon.kanata.calls,
            [("sync", True), ("sync", False), ("restore", None)],
        )

    def test_kanata_error_does_not_break_reconcile(self) -> None:
        fake = FakeAudio()
        daemon = fake.daemon(active_pid=200)

        class BrokenKanata:
            def sync_game_focus(self, is_game: bool) -> str | None:
                raise RuntimeError("offline")

        daemon.kanata = BrokenKanata()
        self.assertTrue(daemon.reconcile(now=0.0))


if __name__ == "__main__":
    unittest.main()
