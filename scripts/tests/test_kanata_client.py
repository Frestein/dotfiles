# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the Kanata TCP layer client."""

import importlib.machinery
import importlib.util
import json
import socket
import sys
import threading
import time
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_config" / "hypr" / "scripts" / "game" / "kanata.py"
loader = importlib.machinery.SourceFileLoader("kanata_client", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
kanata = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = kanata
loader.exec_module(kanata)


class FakeKanataServer:
    def __init__(self) -> None:
        self.listener = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.listener.bind(("127.0.0.1", 0))
        self.listener.listen(5)
        self.listener.settimeout(0.05)
        self.port = self.listener.getsockname()[1]
        self.messages: list[dict[str, object]] = []
        self.stop_event = threading.Event()
        self.thread = threading.Thread(target=self.run, daemon=True)
        self.thread.start()

    def run(self) -> None:
        while not self.stop_event.is_set():
            try:
                connection, _ = self.listener.accept()
            except TimeoutError:
                continue
            except OSError:
                break
            with connection:
                connection.sendall(b'{"LayerChange":{"new":"base"}}\n')
                line = b""
                while not line.endswith(b"\n"):
                    chunk = connection.recv(4096)
                    if not chunk:
                        break
                    line += chunk
                if line:
                    self.messages.append(json.loads(line))

    def close(self) -> None:
        self.stop_event.set()
        self.thread.join(timeout=1.0)
        self.listener.close()

    def wait_for_messages(self, count: int) -> list[dict[str, object]]:
        deadline = time.monotonic() + 1.0
        while len(self.messages) < count and time.monotonic() < deadline:
            time.sleep(0.01)
        return self.messages


class KanataClientTests(unittest.TestCase):
    def test_switches_layer_only_on_state_change(self) -> None:
        server = FakeKanataServer()
        self.addCleanup(server.close)
        client = kanata.KanataClient("127.0.0.1", server.port, timeout=1.0)
        self.assertEqual(client.sync_game_focus(False), "base")
        self.assertIsNone(client.sync_game_focus(False))
        self.assertEqual(client.sync_game_focus(True), "game")
        self.assertIsNone(client.sync_game_focus(True))
        self.assertEqual(client.restore_base(), "base")
        self.assertIsNone(client.restore_base())
        self.assertEqual(
            server.wait_for_messages(3),
            [
                {"ChangeLayer": {"new": "base"}},
                {"ChangeLayer": {"new": "game"}},
                {"ChangeLayer": {"new": "base"}},
            ],
        )

    def test_connection_error_raises_runtime_error(self) -> None:
        probe = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
        probe.close()
        client = kanata.KanataClient("127.0.0.1", port, timeout=0.1)
        with self.assertRaises(RuntimeError):
            client.sync_game_focus(True)
        self.assertTrue(client.last_game_focus)
        self.assertIsNone(client.sync_game_focus(True))


if __name__ == "__main__":
    unittest.main()
