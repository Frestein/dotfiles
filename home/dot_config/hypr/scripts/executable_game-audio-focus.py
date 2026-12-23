#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep game audio audible only while focused and bypass JamesDSP for games."""

from __future__ import annotations

import fcntl
import json
import math
import os
import select
import signal
import socket
import subprocess
import sys
import threading
import time
from dataclasses import dataclass
from typing import Any

from game_detection import GameDetector
from game_names import GameNameResolver
from kanata_client import KanataClient

RECONCILE_INTERVAL = 2.0
SOCKET_TIMEOUT = 0.2
COMMAND_TIMEOUT = 3.0
FADE_DURATION = 0.6
FADE_TICK_INTERVAL = 0.01
FADE_SETTLE_TIME = 0.03
CLEANUP_FADE_DURATION = 0.12


def log(message: str) -> None:
    print(f"game-audio-focus: {message}", file=sys.stderr, flush=True)


def parse_int(value: Any) -> int | None:
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def parse_pid(value: Any) -> int | None:
    pid = parse_int(value)
    return pid if pid is not None and pid > 1 else None


def is_jamesdsp_sink(name: str) -> bool:
    return name.startswith("jamesdsp")


@dataclass
class StreamState:
    pid: int
    volumes: list[int]
    owned_mute: bool = False
    level: float = 1.0
    target: float = 0.0
    fade_start_level: float = 1.0
    fade_started_at: float = 0.0
    fade_active: bool = False
    settle_until: float | None = None


def fade_curve(progress: float) -> float:
    clamped = max(0.0, min(1.0, progress))
    return (1.0 - math.cos(math.pi * clamped)) / 2.0


def client_workspace_key(client: dict[str, Any]) -> tuple[int | None, str] | None:
    workspace = client.get("workspace")
    if not isinstance(workspace, dict):
        return None
    workspace_id = parse_int(workspace.get("id"))
    name = str(workspace.get("name") or workspace.get("id") or "")
    if workspace_id is None and not name:
        return None
    return workspace_id, name


def game_window_moves(
    clients: list[dict[str, Any]],
    active_workspace: tuple[int | None, str] | None,
    detector: GameDetector,
    names: GameNameResolver,
) -> list[tuple[str, str, bool]]:
    moves: list[tuple[str, str, bool]] = []
    for client in clients:
        if not isinstance(client, dict) or client.get("monitor") == -1:
            continue
        address = client.get("address")
        if not isinstance(address, str) or not address:
            continue
        workspace = client_workspace_key(client)
        if workspace is None:
            continue
        pid = parse_pid(client.get("pid"))
        if pid is None:
            continue
        info = detector.game_info(pid)
        if info is None:
            continue
        group, marker = info
        workspace_name = names.workspace_for(
            group,
            marker,
            client.get("title"),
            client.get("class") or client.get("initialClass"),
        )
        if workspace[1] == workspace_name:
            continue
        moves.append((address, workspace_name, workspace == active_workspace))
    return moves


def move_window_expression(address: str, workspace_name: str, follow: bool) -> str:
    follow_option = "" if follow else ", follow = false"
    return (
        f'hl.dsp.window.move({{ workspace = "{workspace_name}"'
        f'{follow_option}, window = "address:{address}" }})'
    )


class GameAudioFocus:
    def __init__(self) -> None:
        self.stop = threading.Event()
        self.dirty = threading.Event()
        self.windows_dirty = threading.Event()
        self.wakeup_r, self.wakeup_w = os.pipe()
        os.set_blocking(self.wakeup_r, False)
        os.set_blocking(self.wakeup_w, False)
        self.hyprland_signature: str | None = None
        self.audio_process: subprocess.Popen[str] | None = None
        self.states: dict[int, StreamState] = {}
        self.pending_loaded: set[int] = set()
        self.known_streams: set[int] = set()
        self.game_detector = GameDetector()
        self.game_names = GameNameResolver()
        self.kanata = KanataClient()

    def runtime_path(self, name: str) -> str:
        runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
        return os.path.join(runtime_dir, name)

    def load_state(self) -> dict[int, StreamState]:
        try:
            with open(self.runtime_path("game-audio-focus.state")) as state_file:
                data = json.load(state_file)
        except (OSError, json.JSONDecodeError):
            return {}
        if not isinstance(data, dict):
            return {}
        states: dict[int, StreamState] = {}
        for raw_index, raw_entry in data.items():
            index = parse_int(raw_index)
            if index is None or not isinstance(raw_entry, dict):
                continue
            pid = parse_pid(raw_entry.get("pid"))
            raw_volumes = raw_entry.get("volumes")
            if pid is None or not isinstance(raw_volumes, list) or not raw_volumes:
                continue
            volumes: list[int] = []
            for raw_volume in raw_volumes:
                value = parse_int(raw_volume)
                if value is None or value < 0:
                    volumes = []
                    break
                volumes.append(value)
            if not volumes:
                continue
            states[index] = StreamState(
                pid=pid,
                volumes=volumes,
                owned_mute=bool(raw_entry.get("owned_mute", False)),
                target=0.0,
            )
        return states

    def save_state(self) -> None:
        path = self.runtime_path("game-audio-focus.state")
        temp_path = f"{path}.tmp"
        data = {
            str(index): {
                "pid": state.pid,
                "volumes": state.volumes,
                "owned_mute": state.owned_mute,
            }
            for index, state in sorted(self.states.items())
        }
        try:
            with open(temp_path, "w") as state_file:
                json.dump(data, state_file)
            os.replace(temp_path, path)
        except OSError as exc:
            log(f"cannot save state: {exc}")

    def notify_dirty(self) -> None:
        self.dirty.set()
        try:
            os.write(self.wakeup_w, b"\0")
        except OSError:
            pass

    def hypr_base(self) -> str:
        runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
        return os.path.join(runtime_dir, "hypr")

    def hyprland_signatures(self) -> list[str]:
        base = self.hypr_base()
        signatures: list[str] = []

        def add(signature: str) -> None:
            if signature not in signatures:
                signatures.append(signature)

        env_signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
        if env_signature:
            add(env_signature)

        candidates: list[tuple[float, str]] = []
        try:
            entries = os.listdir(base)
        except OSError:
            entries = []
        for entry in entries:
            socket_path = os.path.join(base, entry, ".socket2.sock")
            if not os.path.exists(socket_path):
                continue
            try:
                candidates.append((os.path.getmtime(socket_path), entry))
            except OSError:
                continue
        candidates.sort(reverse=True)
        for _, signature in candidates:
            add(signature)
        return signatures

    def connect_hyprland_socket(self) -> tuple[str, socket.socket] | None:
        base = self.hypr_base()
        for signature in self.hyprland_signatures():
            socket_path = os.path.join(base, signature, ".socket2.sock")
            hypr_socket = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            try:
                hypr_socket.connect(socket_path)
            except OSError:
                hypr_socket.close()
                continue
            return signature, hypr_socket
        return None

    def hyprland_env(self) -> dict[str, str]:
        env = os.environ.copy()
        if self.hyprland_signature:
            env["HYPRLAND_INSTANCE_SIGNATURE"] = self.hyprland_signature
        return env

    def run_command(
        self,
        args: list[str],
        env: dict[str, str] | None = None,
    ) -> subprocess.CompletedProcess[str] | None:
        try:
            result = subprocess.run(
                args,
                capture_output=True,
                text=True,
                timeout=COMMAND_TIMEOUT,
                env=env,
                check=False,
            )
        except (OSError, subprocess.TimeoutExpired) as exc:
            log(f"{' '.join(args)} failed: {exc}")
            return None
        if result.returncode != 0:
            log(f"{' '.join(args)} exited with {result.returncode}")
            return None
        return result

    def run_json(
        self,
        args: list[str],
        env: dict[str, str] | None = None,
    ) -> Any | None:
        result = self.run_command(args, env=env)
        if result is None:
            return None
        try:
            return json.loads(result.stdout)
        except json.JSONDecodeError:
            log(f"{' '.join(args)} returned invalid JSON")
            return None

    def hyprctl_json(self, command: str) -> Any | None:
        return self.run_json(["hyprctl", "-j", command], env=self.hyprland_env())

    def pactl_json(self, args: list[str]) -> Any | None:
        return self.run_json(["pactl", "--format=json", *args])

    def pactl_streams(self) -> list[dict[str, Any]] | None:
        data = self.pactl_json(["list", "sink-inputs"])
        if not isinstance(data, list):
            return None
        return [entry for entry in data if isinstance(entry, dict)]

    def pactl_info(self) -> dict[str, Any] | None:
        data = self.pactl_json(["info"])
        return data if isinstance(data, dict) else None

    def pactl_sinks(self) -> list[dict[str, Any]] | None:
        data = self.pactl_json(["list", "sinks"])
        if not isinstance(data, list):
            return None
        return [entry for entry in data if isinstance(entry, dict)]

    def hardware_sink(self) -> tuple[int, str] | None:
        sinks = self.pactl_sinks()
        if not sinks:
            return None
        candidates: list[tuple[int, int, str]] = []
        for sink in sinks:
            index = parse_int(sink.get("index"))
            name = sink.get("name")
            if index is None or not isinstance(name, str) or not name:
                continue
            if is_jamesdsp_sink(name):
                continue
            priority = 0 if sink.get("state") == "RUNNING" else 1
            candidates.append((priority, index, name))
        if not candidates:
            return None
        info = self.pactl_info()
        default_name = info.get("default_sink_name") if info is not None else None
        if isinstance(default_name, str):
            for _, index, name in candidates:
                if name == default_name:
                    return index, name
        candidates.sort()
        _, index, name = candidates[0]
        return index, name

    def move_stream_to_sink(self, index: int, sink_name: str) -> bool:
        return (
            self.run_command(["pactl", "move-sink-input", str(index), sink_name])
            is not None
        )

    def route_stream_to_hardware(
        self,
        index: int,
        stream: dict[str, Any],
        target_sink: tuple[int, str] | None,
    ) -> None:
        if target_sink is None:
            return
        sink_index, sink_name = target_sink
        if parse_int(stream.get("sink")) == sink_index:
            return
        if self.move_stream_to_sink(index, sink_name):
            log(f"route sink-input #{index} to {sink_name}")

    def set_stream_mute(self, index: int, muted: bool) -> bool:
        value = "1" if muted else "0"
        return (
            self.run_command(["pactl", "set-sink-input-mute", str(index), value])
            is not None
        )

    def stream_volumes(self, stream: dict[str, Any]) -> list[int]:
        volume = stream.get("volume")
        channel_map = stream.get("channel_map")
        channel_names: list[str] = []
        if isinstance(channel_map, str):
            channel_names = [
                channel.strip() for channel in channel_map.split(",") if channel.strip()
            ]
        values: list[int] = []
        if isinstance(volume, dict) and volume:
            channels = channel_names
            if not channels or any(channel not in volume for channel in channels):
                channels = list(volume.keys())
            for channel in channels:
                detail = volume.get(channel)
                if not isinstance(detail, dict):
                    values = []
                    break
                value = parse_int(detail.get("value"))
                if value is None or value < 0:
                    values = []
                    break
                values.append(value)
        if values:
            return values
        channels_count = len(channel_names) if channel_names else 2
        return [65536] * max(1, channels_count)

    def set_stream_volumes(self, index: int, volumes: list[int], level: float) -> bool:
        clamped = max(0.0, min(1.0, level))
        values = [str(max(0, round(volume * clamped))) for volume in volumes]
        args = ["pactl", "set-sink-input-volume", str(index), *values]
        return self.run_command(args) is not None

    def pw_client_pids(self) -> dict[int, int]:
        data = self.run_json(["pw-dump"])
        if not isinstance(data, list):
            return {}
        mapping: dict[int, int] = {}
        for obj in data:
            if not isinstance(obj, dict):
                continue
            if obj.get("type") != "PipeWire:Interface:Client":
                continue
            client_id = parse_pid(obj.get("id"))
            info = obj.get("info")
            if client_id is None or not isinstance(info, dict):
                continue
            props = info.get("props")
            if not isinstance(props, dict):
                continue
            pid = parse_pid(props.get("application.process.id")) or parse_pid(
                props.get("pipewire.sec.pid")
            )
            if pid is not None:
                mapping[client_id] = pid
        return mapping

    def resolve_stream_pid(
        self, stream: dict[str, Any], client_pids: dict[int, int] | None
    ) -> tuple[int | None, dict[int, int] | None]:
        props = stream.get("properties")
        if not isinstance(props, dict):
            return None, client_pids
        pid = parse_pid(props.get("application.process.id")) or parse_pid(
            props.get("pipewire.sec.pid")
        )
        if pid is not None:
            return pid, client_pids
        client_id = parse_pid(props.get("client.id"))
        if client_id is None:
            return None, client_pids
        if client_pids is None:
            client_pids = self.pw_client_pids()
        return client_pids.get(client_id), client_pids

    def start_fade(self, state: StreamState, target: float, now: float) -> None:
        state.fade_start_level = max(0.0, min(1.0, state.level))
        state.fade_started_at = now
        state.target = target
        state.fade_active = True
        state.settle_until = None

    def restore_state_volume(self, index: int, state: StreamState) -> None:
        if state.fade_active or state.settle_until is not None or state.level < 1.0:
            self.set_stream_volumes(index, state.volumes, 1.0)

    def handle_unfocused(
        self,
        index: int,
        pid: int,
        stream: dict[str, Any],
        state: StreamState | None,
        muted: bool,
        now: float,
    ) -> bool:
        if muted:
            if state is not None and not state.owned_mute:
                if state.level < 1.0 or state.settle_until is not None:
                    self.set_stream_volumes(index, state.volumes, 1.0)
                self.states.pop(index, None)
                return True
            return False
        if state is not None:
            if state.owned_mute:
                if self.set_stream_mute(index, True):
                    state.target = 0.0
                    state.fade_active = False
                    state.settle_until = None
                    log(f"mute sink-input #{index}")
                return False
            if state.target == 0.0 and (
                state.fade_active or state.settle_until is not None
            ):
                return False
            self.start_fade(state, 0.0, now)
            return False
        volumes = self.stream_volumes(stream)
        if index not in self.known_streams:
            if self.set_stream_mute(index, True):
                self.states[index] = StreamState(
                    pid=pid,
                    volumes=volumes,
                    owned_mute=True,
                    level=0.0,
                )
                log(f"mute sink-input #{index}")
                return True
            return False
        self.states[index] = StreamState(
            pid=pid,
            volumes=volumes,
            level=1.0,
            target=0.0,
            fade_start_level=1.0,
            fade_started_at=now,
            fade_active=True,
        )
        return True

    def handle_focused(
        self,
        index: int,
        state: StreamState | None,
        muted: bool,
        now: float,
    ) -> bool:
        if muted:
            if state is not None and state.owned_mute:
                if self.set_stream_volumes(index, state.volumes, 0.0):
                    if self.set_stream_mute(index, False):
                        state.owned_mute = False
                        state.level = 0.0
                        self.start_fade(state, 1.0, now)
                        log(f"unmute sink-input #{index}")
                        return True
                    state.level = 0.0
                return False
            if state is not None:
                if state.level < 1.0 or state.settle_until is not None:
                    self.set_stream_volumes(index, state.volumes, 1.0)
                self.states.pop(index, None)
                return True
            return False
        if state is None:
            return False
        if state.owned_mute:
            if state.level < 1.0:
                self.set_stream_volumes(index, state.volumes, 1.0)
            self.states.pop(index, None)
            return True
        if state.fade_active and state.target == 1.0:
            return False
        if (
            state.level < 1.0
            or state.target != 1.0
            or not state.fade_active
            or state.settle_until is not None
        ):
            self.start_fade(state, 1.0, now)
            return False
        self.states.pop(index, None)
        return True

    def reconcile(self, now: float | None = None) -> bool:
        if now is None:
            now = time.monotonic()
        active_window = self.hyprctl_json("activewindow")
        if active_window is None:
            return False
        active_pid = (
            parse_pid(active_window.get("pid"))
            if isinstance(active_window, dict)
            else None
        )
        active_group = (
            self.game_detector.game_group(active_pid)
            if active_pid is not None
            else None
        )
        self.update_kanata_layer(active_group is not None)

        streams = self.pactl_streams()
        if streams is None:
            return False

        client_pids: dict[int, int] | None = None
        current_streams: dict[int, int | None] = {}
        target_sink: tuple[int, str] | None = None
        target_sink_loaded = False
        changed = False
        for stream in streams:
            index = parse_int(stream.get("index"))
            if index is None:
                continue
            muted = bool(stream.get("mute", False))
            pid, client_pids = self.resolve_stream_pid(stream, client_pids)
            current_streams[index] = pid
            state = self.states.get(index)
            if state is not None and pid is not None and state.pid != pid:
                self.states.pop(index, None)
                self.pending_loaded.discard(index)
                state = None
                changed = True

            if index in self.pending_loaded and state is not None:
                if pid is None:
                    continue
                self.pending_loaded.discard(index)
                if state.owned_mute and muted:
                    state.level = 0.0
                    state.target = 0.0
                    state.fade_start_level = 0.0
                    state.fade_active = False
                    state.settle_until = None
                    changed = True
                else:
                    self.set_stream_volumes(index, state.volumes, 1.0)
                    self.states.pop(index, None)
                    state = None
                    changed = True

            if pid is None:
                continue
            group = self.game_detector.game_group(pid)
            if group is None:
                if state is not None:
                    self.restore_state_volume(index, state)
                    if state.owned_mute and muted:
                        self.set_stream_mute(index, False)
                    self.states.pop(index, None)
                    changed = True
                continue

            if not target_sink_loaded:
                target_sink = self.hardware_sink()
                target_sink_loaded = True
            self.route_stream_to_hardware(index, stream, target_sink)

            if state is None and muted and index not in self.known_streams:
                recovered = self.stream_volumes(stream)
                if not any(recovered):
                    recovered = [65536] * len(recovered)
                state = StreamState(
                    pid=pid,
                    volumes=recovered,
                    owned_mute=True,
                    level=1.0,
                )
                self.states[index] = state
                changed = True
                log(f"recover stale mute on sink-input #{index}")
                if group != active_group:
                    self.set_stream_volumes(index, recovered, 1.0)

            if group != active_group:
                if self.handle_unfocused(index, pid, stream, state, muted, now):
                    changed = True
            elif self.handle_focused(index, state, muted, now):
                changed = True

        for index, state in list(self.states.items()):
            if index not in current_streams or (
                current_streams[index] is not None
                and current_streams[index] != state.pid
            ):
                self.states.pop(index, None)
                self.pending_loaded.discard(index)
                changed = True
        for index in list(self.pending_loaded):
            if (
                index not in current_streams
                and self.states.pop(index, None) is not None
            ):
                self.pending_loaded.discard(index)
                changed = True
        self.known_streams = set(current_streams)
        if changed:
            self.save_state()
        return True

    def advance_fades(self, now: float) -> None:
        changed = False
        for index, state in list(self.states.items()):
            if state.settle_until is not None:
                if now < state.settle_until:
                    continue
                if self.set_stream_mute(index, True):
                    self.set_stream_volumes(index, state.volumes, 1.0)
                    state.owned_mute = True
                    state.level = 1.0
                    state.target = 0.0
                    state.fade_active = False
                    state.settle_until = None
                    log(f"mute sink-input #{index}")
                else:
                    state.fade_active = False
                    state.settle_until = None
                changed = True
                continue
            if not state.fade_active:
                continue
            progress = max(0.0, (now - state.fade_started_at) / FADE_DURATION)
            progress = min(1.0, progress)
            level = state.fade_start_level + (
                state.target - state.fade_start_level
            ) * fade_curve(progress)
            if progress >= 1.0:
                level = state.target
            if not self.set_stream_volumes(index, state.volumes, level):
                continue
            state.level = level
            if progress < 1.0:
                continue
            state.fade_active = False
            if state.target <= 0.0:
                state.level = 0.0
                state.settle_until = now + FADE_SETTLE_TIME
            else:
                self.set_stream_volumes(index, state.volumes, 1.0)
                state.level = 1.0
                self.states.pop(index, None)
                changed = True
        if changed:
            self.save_state()

    def fade_stream_sync(
        self,
        index: int,
        volumes: list[int],
        start_level: float,
        duration: float,
    ) -> None:
        start_level = max(0.0, min(1.0, start_level))
        steps = max(1, round(duration / 0.01))
        for step in range(1, steps + 1):
            progress = step / steps
            level = start_level + (1.0 - start_level) * fade_curve(progress)
            self.set_stream_volumes(index, volumes, level)
            if step < steps:
                time.sleep(duration / steps)
        self.set_stream_volumes(index, volumes, 1.0)

    def cleanup(self) -> None:
        if not self.states:
            return
        streams = self.pactl_streams()
        current_streams: dict[int, tuple[int | None, bool]] = {}
        client_pids: dict[int, int] | None = None
        if streams is not None:
            for stream in streams:
                index = parse_int(stream.get("index"))
                if index is None:
                    continue
                pid, client_pids = self.resolve_stream_pid(stream, client_pids)
                current_streams[index] = (pid, bool(stream.get("mute", False)))
        for index, state in sorted(self.states.items()):
            muted = False
            if streams is not None:
                if index not in current_streams:
                    continue
                current_pid, muted = current_streams[index]
                if current_pid is not None and current_pid != state.pid:
                    continue
            if state.owned_mute and (muted or streams is None):
                self.set_stream_volumes(index, state.volumes, 0.0)
                if self.set_stream_mute(index, False):
                    log(f"unmute sink-input #{index} on exit")
                    self.fade_stream_sync(
                        index, state.volumes, 0.0, CLEANUP_FADE_DURATION
                    )
                else:
                    self.set_stream_volumes(index, state.volumes, 1.0)
            elif muted:
                self.set_stream_volumes(index, state.volumes, 1.0)
            elif state.level < 1.0:
                self.fade_stream_sync(
                    index, state.volumes, state.level, CLEANUP_FADE_DURATION
                )
        self.states.clear()
        self.pending_loaded.clear()
        self.save_state()

    def watch_audio(self) -> None:
        try:
            process = subprocess.Popen(
                ["pactl", "subscribe"],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
            )
        except OSError as exc:
            log(f"pactl subscribe failed: {exc}")
            return
        self.audio_process = process
        assert process.stdout is not None
        try:
            for line in process.stdout:
                if self.stop.is_set():
                    break
                if "sink-input" in line and ("'new'" in line or "'remove'" in line):
                    self.notify_dirty()
        except (OSError, ValueError):
            pass
        finally:
            if process.poll() is None:
                process.terminate()

    def safe_reconcile(self) -> None:
        try:
            self.reconcile()
        except Exception as exc:  # noqa: BLE001 - keep the daemon alive
            log(f"reconcile failed: {exc}")

    def update_kanata_layer(self, is_game: bool) -> None:
        try:
            layer = self.kanata.sync_game_focus(is_game)
        except RuntimeError as exc:
            log(str(exc))
            return
        if layer is not None:
            log(f"kanata layer -> {layer}")

    def restore_kanata_base(self) -> None:
        try:
            layer = self.kanata.restore_base()
        except RuntimeError as exc:
            log(str(exc))
            return
        if layer is not None:
            log(f"kanata layer -> {layer}")

    def place_game_windows(self) -> None:
        clients_data = self.hyprctl_json("clients")
        if not isinstance(clients_data, list):
            return
        clients = [client for client in clients_data if isinstance(client, dict)]
        active_window = self.hyprctl_json("activewindow")
        active_workspace = (
            client_workspace_key(active_window)
            if isinstance(active_window, dict)
            else None
        )
        for address, workspace_name, follow in game_window_moves(
            clients, active_workspace, self.game_detector, self.game_names
        ):
            expression = move_window_expression(address, workspace_name, follow)
            if self.run_command(["hyprctl", "dispatch", expression]) is not None:
                log(f"move game window {address} to workspace {workspace_name}")

    def safe_place_game_windows(self) -> None:
        try:
            self.place_game_windows()
        except Exception as exc:  # noqa: BLE001 - keep the daemon alive
            log(f"window placement failed: {exc}")

    def safe_advance_fades(self, now: float) -> None:
        try:
            self.advance_fades(now)
        except Exception as exc:  # noqa: BLE001 - keep the daemon alive
            log(f"fade failed: {exc}")

    def has_active_fades(self) -> bool:
        return any(
            state.fade_active or state.settle_until is not None
            for state in self.states.values()
        )

    def run(self) -> int:
        signal.signal(signal.SIGTERM, lambda _signum, _frame: self.stop.set())
        signal.signal(signal.SIGINT, lambda _signum, _frame: self.stop.set())

        self.states = self.load_state()
        self.pending_loaded = set(self.states)
        watcher = threading.Thread(target=self.watch_audio, daemon=True)
        watcher.start()
        log("started")

        buffer = b""
        try:
            while not self.stop.is_set():
                connection = self.connect_hyprland_socket()
                if connection is None:
                    self.stop.wait(1.0)
                    continue
                signature, hypr_socket = connection
                self.hyprland_signature = signature

                try:
                    self.safe_reconcile()
                    self.safe_place_game_windows()
                    last_reconcile = time.monotonic()
                    while not self.stop.is_set():
                        now = time.monotonic()
                        if self.windows_dirty.is_set():
                            self.windows_dirty.clear()
                            self.safe_place_game_windows()
                        if (
                            self.dirty.is_set()
                            or now - last_reconcile >= RECONCILE_INTERVAL
                        ):
                            self.dirty.clear()
                            self.safe_reconcile()
                            last_reconcile = time.monotonic()
                        if self.has_active_fades():
                            self.safe_advance_fades(time.monotonic())

                        timeout = (
                            FADE_TICK_INTERVAL
                            if self.has_active_fades()
                            else SOCKET_TIMEOUT
                        )
                        readable, _, _ = select.select(
                            [hypr_socket, self.wakeup_r], [], [], timeout
                        )
                        if not readable:
                            continue
                        if self.wakeup_r in readable:
                            try:
                                os.read(self.wakeup_r, 4096)
                            except OSError:
                                pass
                        if hypr_socket not in readable:
                            continue
                        try:
                            data = hypr_socket.recv(4096)
                        except OSError:
                            break
                        if not data:
                            break
                        buffer += data
                        while b"\n" in buffer:
                            raw_line, buffer = buffer.split(b"\n", 1)
                            line = raw_line.decode(errors="replace")
                            if line.startswith("activewindow"):
                                self.dirty.set()
                            elif line.startswith("openwindow"):
                                self.windows_dirty.set()
                finally:
                    hypr_socket.close()
                    buffer = b""

                if not self.stop.is_set():
                    self.stop.wait(1.0)
        finally:
            if self.audio_process is not None and self.audio_process.poll() is None:
                self.audio_process.terminate()
            self.cleanup()
            self.restore_kanata_base()
            log("stopped")
            for fd in (self.wakeup_r, self.wakeup_w):
                try:
                    os.close(fd)
                except OSError:
                    pass
        return 0


def acquire_lock() -> int | None:
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    path = os.path.join(runtime_dir, "game-audio-focus.lock")
    try:
        lock_fd = os.open(path, os.O_WRONLY | os.O_CREAT, 0o600)
    except OSError:
        return None
    try:
        fcntl.flock(lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        os.close(lock_fd)
        return None
    return lock_fd


def main() -> int:
    lock_fd = acquire_lock()
    if lock_fd is None:
        log("already running or lock unavailable")
        return 1
    try:
        return GameAudioFocus().run()
    finally:
        os.close(lock_fd)


if __name__ == "__main__":
    sys.exit(main())
