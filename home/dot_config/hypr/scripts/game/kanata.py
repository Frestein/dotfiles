# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Minimal TCP client for switching Kanata layers from game focus."""

from __future__ import annotations

import json
import socket

KANATA_HOST = "127.0.0.1"
KANATA_PORT = 10000
KANATA_TIMEOUT = 0.5
GAME_LAYER = "game"
BASE_LAYER = "base"


class KanataClient:
    def __init__(
        self,
        host: str = KANATA_HOST,
        port: int = KANATA_PORT,
        timeout: float = KANATA_TIMEOUT,
    ) -> None:
        self.host = host
        self.port = port
        self.timeout = timeout
        self.last_game_focus: bool | None = None

    def send_layer(self, layer: str) -> None:
        payload = json.dumps({"ChangeLayer": {"new": layer}}).encode("utf-8") + b"\n"
        try:
            with socket.create_connection(
                (self.host, self.port), timeout=self.timeout
            ) as connection:
                connection.sendall(payload)
        except OSError as exc:
            raise RuntimeError(f"kanata layer {layer} failed: {exc}") from exc

    def sync_game_focus(self, is_game: bool) -> str | None:
        if is_game == self.last_game_focus:
            return None
        self.last_game_focus = is_game
        layer = GAME_LAYER if is_game else BASE_LAYER
        self.send_layer(layer)
        return layer

    def restore_base(self) -> str | None:
        if self.last_game_focus is not True:
            return None
        self.last_game_focus = False
        self.send_layer(BASE_LAYER)
        return BASE_LAYER
