# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the Waybar status and meter scripts."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "home" / "dot_config" / "waybar" / "scripts"
CONFIG = REPO_ROOT / "home" / "dot_config" / "waybar" / "config.jsonc"
STYLE = REPO_ROOT / "home" / "dot_config" / "waybar" / "style.css"
AUTO_HIDE_LOCK = SCRIPTS / "auto-hide" / "executable_toggle-lock.sh"


def load_script(module_name: str, filename: str) -> types.ModuleType:
    path = SCRIPTS / filename
    spec = importlib.util.spec_from_file_location(module_name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load {path}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


disk_usage = load_script("waybar_disk_usage", "executable_disk-usage.py")
memory_swap = load_script("waybar_memory_swap", "executable_memory-swap.py")
network_status = load_script("waybar_network_status", "executable_network-status.py")
temperature_state = load_script(
    "waybar_temperature_state", "executable_temperature-state.py"
)


def run_json_main(module: types.ModuleType, argv: list[str]) -> dict[str, object]:
    stdout = io.StringIO()
    with (
        mock.patch.object(sys, "argv", argv),
        contextlib.redirect_stdout(stdout),
    ):
        result = module.main()
    if result != 0:
        raise AssertionError(f"unexpected exit status: {result}")
    return json.loads(stdout.getvalue())


def load_waybar_config() -> dict[str, object]:
    text = CONFIG.read_text(encoding="utf-8")
    chars: list[str] = []
    in_string = False
    escaped = False
    index = 0
    while index < len(text):
        char = text[index]
        if in_string:
            chars.append(char)
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            index += 1
            continue
        if char == '"':
            in_string = True
            chars.append(char)
            index += 1
            continue
        if char == "/" and index + 1 < len(text) and text[index + 1] == "/":
            while index < len(text) and text[index] != "\n":
                index += 1
            continue
        chars.append(char)
        index += 1
    return json.loads("".join(chars))


class LayoutStatusTests(unittest.TestCase):
    def run_layout(self, tiled_layout: str) -> dict[str, object]:
        if shutil.which("jq") is None:
            self.skipTest("jq is required")
        with tempfile.TemporaryDirectory() as directory:
            fake_bin = Path(directory)
            fake_hyprctl = fake_bin / "hyprctl"
            fake_hyprctl.write_text(
                "#!/bin/sh\n"
                'printf \'%s\\n\' "{\\"tiledLayout\\":\\"$FAKE_LAYOUT\\"}"\n',
                encoding="utf-8",
            )
            fake_hyprctl.chmod(0o755)
            env = os.environ.copy()
            env["PATH"] = f"{fake_bin}:{env['PATH']}"
            env["FAKE_LAYOUT"] = tiled_layout
            result = subprocess.run(
                ["sh", str(SCRIPTS / "executable_hyprland-get-layout.sh")],
                check=True,
                capture_output=True,
                text=True,
                env=env,
            )
        return json.loads(result.stdout)

    def test_bracketed_layout_payloads(self) -> None:
        self.assertEqual(
            self.run_layout("monocle"),
            {
                "text": '<span foreground="#a89984">[</span>M'
                '<span foreground="#a89984">]</span>',
                "tooltip": '<b>Layout</b> <span foreground="#fabd2f">Monocle</span>\n'
                '<span foreground="#83a598">Click:</span> Switch to '
                '<span foreground="#83a598">Dwindle</span>',
                "class": "monocle",
            },
        )
        self.assertEqual(
            self.run_layout("dwindle"),
            {
                "text": '<span foreground="#a89984">[</span>D'
                '<span foreground="#a89984">]</span>',
                "tooltip": '<b>Layout</b> <span foreground="#83a598">Dwindle</span>\n'
                '<span foreground="#83a598">Click:</span> Switch to '
                '<span foreground="#fabd2f">Monocle</span>',
                "class": "dwindle",
            },
        )


class AutoHideLockTests(unittest.TestCase):
    def run_status(self, *, locked: bool) -> dict[str, object]:
        with tempfile.TemporaryDirectory() as directory:
            runtime = Path(directory)
            if locked:
                (runtime / "waybar-auto-hide.lock").touch()
            env = os.environ.copy()
            env["XDG_RUNTIME_DIR"] = str(runtime)
            result = subprocess.run(
                ["sh", str(AUTO_HIDE_LOCK), "--status"],
                check=True,
                capture_output=True,
                text=True,
                env=env,
            )
        return json.loads(result.stdout)

    def test_unlocked_tooltip_uses_pango(self) -> None:
        payload = self.run_status(locked=False)
        self.assertEqual(payload["text"], "")
        self.assertEqual(payload["class"], "unlocked")
        self.assertEqual(
            payload["tooltip"],
            "<b>Waybar auto-hide</b> <span foreground='#83a598'>unlocked</span>",
        )

    def test_locked_tooltip_uses_pango(self) -> None:
        payload = self.run_status(locked=True)
        self.assertEqual(payload["text"], "")
        self.assertEqual(payload["class"], "locked")
        self.assertEqual(
            payload["tooltip"],
            "<b>Waybar auto-hide</b> <span foreground='#fabd2f'>locked</span>",
        )


class WaybarConfigTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.config = load_waybar_config()

    def test_layout_tray_and_submap_wiring(self) -> None:
        self.assertNotIn(
            "custom/hyprland-layout",
            self.config["modules-left"],
        )
        self.assertEqual(
            self.config["modules-right"][-1],
            "custom/hyprland-layout",
        )
        self.assertEqual(
            self.config["modules-right"][0],
            "group/tray-collapsible",
        )
        self.assertFalse(
            self.config["group/tray-collapsible"]["drawer"]["transition-left-to-right"]
        )
        self.assertEqual(self.config["custom/tray-icon"]["format"], "")
        self.assertEqual(self.config["hyprland/submap"]["format"], "󰘳 {}")

    def test_layout_brackets_stay_inside_damaged_region(self) -> None:
        style = STYLE.read_text(encoding="utf-8")
        self.assertIn(
            ".modules-left {\n\tpadding: 0 4px;\n}",
            style,
        )
        self.assertIn(
            ".modules-right {\n\tpadding: 0 0 0 4px;\n}",
            style,
        )
        layout_rule = style.split("#custom-hyprland-layout {", 1)[1].split("}", 1)[0]
        self.assertNotIn("margin-left", layout_rule)
        self.assertNotIn("margin-right", layout_rule)
        self.assertNotIn("border", layout_rule)
        self.assertIn("color: @bright4;", layout_rule)
        self.assertIn("padding-left: 8px;", layout_rule)
        self.assertIn("padding-right: 8px;", layout_rule)
        self.assertIn("transition-property: background-color;", layout_rule)
        self.assertIn("transition-duration: 0.12s;", layout_rule)
        monocle_rule = style.split("#custom-hyprland-layout.monocle {", 1)[1].split(
            "}", 1
        )[0]
        self.assertNotIn("border", monocle_rule)
        self.assertIn("color: @bright3;", monocle_rule)

    def test_icon_formats(self) -> None:
        self.assertEqual(self.config["hyprland/language"]["format"], "{short} 󰌌")
        self.assertEqual(self.config["custom/jamesdsp"]["format"], "{} ")
        self.assertEqual(
            self.config["custom/memory-swap"]["format"],
            "{}% 󰯍",
        )

    def test_failed_systemd_units_module(self) -> None:
        modules = self.config["modules-left"]
        index = modules.index("systemd-failed-units")
        self.assertEqual(modules[index - 1], "custom/chezmoi")
        module = self.config["systemd-failed-units"]
        self.assertEqual(module["format"], "󰀩 {nr_failed}")
        self.assertTrue(module["hide-on-ok"])
        self.assertTrue(module["system"])
        self.assertTrue(module["user"])
        self.assertIn("{failed_units_list}", module["tooltip-format"])

    def test_click_bindings_and_microphone_menu(self) -> None:
        timer = self.config["custom/timer"]
        self.assertEqual(timer["on-click"], "timerctl --cancel")
        self.assertEqual(timer["on-click-right"], "timerctl --menu")
        chezmoi = self.config["custom/chezmoi"]
        self.assertIn("DELTA_PAGER=less -R -+F", chezmoi["on-click"])
        for module in ("wireplumber#source", "wireplumber#source-value"):
            config = self.config[module]
            self.assertEqual(config["menu"], "on-click-right")
            self.assertTrue(
                str(config["menu-file"]).endswith("/waybar/modules/audio.xml")
            )
            self.assertIn("pavucontrol", config["menu-actions"])
            self.assertIn("pwmenu", config["menu-actions"])

    def test_remaining_tooltips_use_pango_markup(self) -> None:
        for module in (
            "custom/session-icon",
            "custom/session-lock",
            "custom/session-logout",
            "custom/session-reboot",
            "custom/session-shutdown",
        ):
            self.assertIn("<span", str(self.config[module]["tooltip-format"]))

    def test_temperature_thresholds_match_config(self) -> None:
        cpu = self.config["temperature#cpu"]
        gpu = self.config["temperature#gpu"]
        self.assertEqual(
            temperature_state.SENSORS,
            (
                (
                    "coretemp",
                    "temp1_input",
                    cpu["warning-threshold"],
                    cpu["critical-threshold"],
                ),
                (
                    "amdgpu",
                    "temp1_input",
                    gpu["warning-threshold"],
                    gpu["critical-threshold"],
                ),
            ),
        )


class DiskUsageTests(unittest.TestCase):
    def test_format_size(self) -> None:
        self.assertEqual(disk_usage.format_size(512), "512 B")
        self.assertEqual(disk_usage.format_size(1536), "1.5 KiB")
        self.assertEqual(disk_usage.format_size(2 * 1024**3), "2.0 GiB")

    def test_load_usage_uses_df_style_denominator(self) -> None:
        stats = types.SimpleNamespace(
            f_frsize=1000,
            f_bsize=1000,
            f_blocks=100,
            f_bfree=50,
            f_bavail=40,
        )
        with mock.patch.object(disk_usage.os, "statvfs", return_value=stats):
            self.assertEqual(
                disk_usage.load_usage("/"),
                (100000.0, 50000.0, 40000.0, 56),
            )

    def test_payload_puts_value_before_label_and_classifies_thresholds(self) -> None:
        cases = (
            (69, "normal"),
            (70, "warning"),
            (89, "warning"),
            (90, "critical"),
        )
        for percentage, expected_class in cases:
            with mock.patch.object(
                disk_usage,
                "load_usage",
                return_value=(1000.0, float(percentage), 0.0, percentage),
            ):
                payload = run_json_main(
                    disk_usage,
                    [
                        "disk-usage.py",
                        "--path",
                        "/",
                        "--label",
                        "/",
                        "--name",
                        "Root",
                    ],
                )
            self.assertEqual(payload["text"], f"{percentage}% /")
            self.assertEqual(payload["class"], expected_class)
            self.assertIn("Root:", str(payload["tooltip"]))

    def test_unavailable_filesystem_hides_text(self) -> None:
        with mock.patch.object(disk_usage, "load_usage", side_effect=OSError):
            payload = run_json_main(
                disk_usage,
                ["disk-usage.py", "--path", "/", "--label", "/", "--name", "Root"],
            )
        self.assertEqual(payload, {"text": "", "tooltip": "Root: unavailable"})


class MemorySwapTests(unittest.TestCase):
    def write_meminfo(self, directory: str, total: int, free: int) -> Path:
        path = Path(directory) / "meminfo"
        path.write_text(
            f"SwapTotal: {total} kB\nSwapFree: {free} kB\n",
            encoding="utf-8",
        )
        return path

    def test_percentage_and_thresholds(self) -> None:
        cases = (
            (1000, 500, 50, "normal"),
            (1000, 250, 75, "warning"),
            (1000, 100, 90, "critical"),
            (0, 0, 0, "normal"),
        )
        with tempfile.TemporaryDirectory() as directory:
            for total, free, expected_percentage, expected_class in cases:
                meminfo = self.write_meminfo(directory, total, free)
                with mock.patch.object(memory_swap, "MEMINFO", meminfo):
                    payload = run_json_main(memory_swap, ["memory-swap.py"])
                self.assertEqual(payload["text"], str(expected_percentage))
                self.assertEqual(payload["class"], expected_class)
                self.assertNotIn("tooltip", payload)


class MemoryIconShellTests(unittest.TestCase):
    def run_memory_icon(self, percentage: int, *args: str) -> dict[str, object]:
        with tempfile.TemporaryDirectory() as directory:
            fake_bin = Path(directory)
            fake_free = fake_bin / "free"
            fake_free.write_text(
                "#!/bin/sh\n"
                f'printf "              total        used        free\\n'
                f'Mem: 100 {percentage} 0\\nSwap: 0 0 0\\n"\n',
                encoding="utf-8",
            )
            fake_free.chmod(0o755)
            env = os.environ.copy()
            env["PATH"] = f"{fake_bin}:{env['PATH']}"
            result = subprocess.run(
                ["sh", str(SCRIPTS / "executable_memory-usage.sh"), *args],
                check=True,
                capture_output=True,
                text=True,
                env=env,
            )
        return json.loads(result.stdout)

    def test_hover_below_threshold(self) -> None:
        self.assertEqual(
            self.run_memory_icon(50),
            {"text": "", "class": "normal"},
        )
        self.assertEqual(
            self.run_memory_icon(50, "--hover"),
            {"text": "50%", "class": "normal"},
        )

    def test_threshold_order_and_hover_hiding(self) -> None:
        self.assertEqual(
            self.run_memory_icon(75),
            {"text": "75% ", "class": "warning"},
        )
        self.assertEqual(
            self.run_memory_icon(75, "--hover"),
            {"text": ""},
        )
        self.assertEqual(
            self.run_memory_icon(90),
            {"text": "90% ", "class": "critical"},
        )
        self.assertEqual(
            self.run_memory_icon(90, "--hover"),
            {"text": ""},
        )


class TemperatureStateTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.hwmon = Path(self.tempdir.name)

    def add_sensor(self, name: str, value: str) -> None:
        index = len(list(self.hwmon.iterdir()))
        directory = self.hwmon / f"hwmon{index}"
        directory.mkdir()
        (directory / "name").write_text(name + "\n", encoding="utf-8")
        (directory / "temp1_input").write_text(value + "\n", encoding="utf-8")

    def test_worst_state_across_sensors(self) -> None:
        self.add_sensor("coretemp", "66000")
        self.add_sensor("amdgpu", "81000")
        with mock.patch.object(temperature_state, "HWMON_ROOT", self.hwmon):
            self.assertEqual(temperature_state.worst_state(), "warning")
        self.add_sensor("coretemp2", "73000")
        with mock.patch.object(temperature_state, "HWMON_ROOT", self.hwmon):
            self.assertEqual(temperature_state.worst_state(), "critical")

    def test_worst_state_checks_all_matching_sensors(self) -> None:
        self.add_sensor("coretemp", "50000")
        self.add_sensor("coretemp", "73000")
        with mock.patch.object(temperature_state, "HWMON_ROOT", self.hwmon):
            self.assertEqual(temperature_state.worst_state(), "critical")

    def test_normal_temperature_payload(self) -> None:
        self.add_sensor("coretemp", "50000")
        with (
            mock.patch.object(temperature_state, "HWMON_ROOT", self.hwmon),
            mock.patch.object(
                sys,
                "argv",
                ["temperature-state.py"],
            ),
        ):
            stdout = io.StringIO()
            with contextlib.redirect_stdout(stdout):
                self.assertEqual(temperature_state.main(), 0)
        self.assertEqual(
            json.loads(stdout.getvalue()),
            {"text": "", "class": "normal"},
        )


class NetworkStatusTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        state_dir = Path(self.tempdir.name)
        self.cache_patches = (
            mock.patch.object(network_status, "STATE_DIR", state_dir),
            mock.patch.object(network_status, "CACHE_FILE", state_dir / "network.json"),
            mock.patch.object(network_status, "CACHE_LOCK", state_dir / "network.lock"),
        )
        for patch in self.cache_patches:
            patch.start()
        self.addCleanup(self._stop_patches)

    def _stop_patches(self) -> None:
        for patch in reversed(self.cache_patches):
            patch.stop()

    def status(self, **overrides: object) -> dict[str, object]:
        payload: dict[str, object] = {
            "time": 1000.0,
            "interface": "eth0",
            "state": "ethernet",
            "ip": "192.168.1.2",
            "essid": None,
            "signal": None,
            "rx": 0,
            "tx": 0,
            "down": 0.0,
            "up": 0.0,
        }
        payload.update(overrides)
        return payload

    def run_network(self, *args: str) -> dict[str, object]:
        with mock.patch.object(
            network_status,
            "read_status",
            return_value=self.status(down=0.0, up=0.0),
        ):
            return run_json_main(network_status, ["network-status.py", *args])

    def test_format_speed(self) -> None:
        self.assertEqual(network_status.format_speed(0), "0 B/s")
        self.assertEqual(network_status.format_speed(1024), "1.0 KiB/s")
        self.assertEqual(network_status.format_speed(2 * 1024 * 1024), "2.0 MiB/s")

    def test_tooltip_escapes_dynamic_text(self) -> None:
        markup = network_status.tooltip_markup(
            "wifi", "wlan0", "10.0.0.2", "a&b<c>", 80, 1024.0, 0.0
        )
        self.assertIn("a&amp;b&lt;c&gt;", markup)
        self.assertIn("Signal:</span> 80%", markup)

    def test_leader_and_hover_order_below_threshold(self) -> None:
        payload = self.run_network()
        self.assertEqual(payload["text"], "󰈀")
        self.assertEqual(payload["class"], "ethernet")
        with mock.patch.object(
            network_status,
            "read_status",
            return_value=self.status(down=1024.0, up=0.0),
        ):
            payload = run_json_main(network_status, ["network-status.py", "--hover"])
        self.assertEqual(payload["text"], "1.0 KiB/s")

    def test_wifi_icon(self) -> None:
        wifi = self.status(state="wifi", essid="test")
        with mock.patch.object(network_status, "read_status", return_value=wifi):
            payload = run_json_main(network_status, ["network-status.py"])
        self.assertEqual(payload["text"], "󰖩")

    def test_threshold_puts_speed_before_icon_and_hides_hover_value(self) -> None:
        status = self.status(down=2.0 * 1024 * 1024, up=0.0)
        with mock.patch.object(network_status, "read_status", return_value=status):
            payload = run_json_main(network_status, ["network-status.py"])
            self.assertEqual(payload["text"], "2.0 MiB/s 󰈀")
        with mock.patch.object(network_status, "read_status", return_value=status):
            payload = run_json_main(network_status, ["network-status.py", "--hover"])
            self.assertEqual(payload["text"], "")

    def test_linked_and_disconnected_states(self) -> None:
        linked = self.status(state="linked", ip=None)
        with mock.patch.object(network_status, "read_status", return_value=linked):
            self.assertEqual(
                run_json_main(network_status, ["network-status.py"])["text"],
                "󰩩",
            )
            self.assertEqual(
                run_json_main(network_status, ["network-status.py", "--hover"])["text"],
                "No IP",
            )
        disconnected = self.status(state="disconnected", interface=None, ip=None)
        with mock.patch.object(
            network_status, "read_status", return_value=disconnected
        ):
            self.assertEqual(
                run_json_main(network_status, ["network-status.py"])["text"],
                "󱖣",
            )
            self.assertEqual(
                run_json_main(network_status, ["network-status.py", "--hover"])["text"],
                "Disconnected",
            )

    def test_status_cache_avoids_duplicate_probes_and_computes_speed(self) -> None:
        counters = [(1000, 1000)]
        times = [1000.0, 1000.2, 1002.0, 1002.1]
        ip_calls = 0

        def read_ip(_interface: str) -> str:
            nonlocal ip_calls
            ip_calls += 1
            return "192.168.1.2"

        def read_counters(_interface: str) -> tuple[int, int]:
            return counters[0]

        patches = (
            mock.patch.object(
                network_status, "read_default_interface", return_value="eth0"
            ),
            mock.patch.object(network_status, "is_up", return_value=True),
            mock.patch.object(network_status, "is_wireless", return_value=False),
            mock.patch.object(network_status, "read_ip", side_effect=read_ip),
            mock.patch.object(
                network_status, "read_counters", side_effect=read_counters
            ),
            mock.patch.object(
                network_status.time, "monotonic", side_effect=lambda: times.pop(0)
            ),
        )
        with contextlib.ExitStack() as stack:
            for patch in patches:
                stack.enter_context(patch)
            first = network_status.read_status()
            self.assertEqual(first["down"], 0.0)
            self.assertEqual(ip_calls, 1)

            counters[0] = (5000, 3000)
            cached = network_status.read_status()
            self.assertEqual(cached["down"], 0.0)
            self.assertEqual(ip_calls, 1)

            counters[0] = (1000 + 4 * 1024 * 1024, 1000)
            refreshed = network_status.read_status()
            self.assertEqual(refreshed["down"], 2.0 * 1024 * 1024)
            self.assertEqual(ip_calls, 2)

            counters[0] = (0, 0)
            still_cached = network_status.read_status()
            self.assertEqual(still_cached["down"], 2.0 * 1024 * 1024)
            self.assertEqual(ip_calls, 2)


class NotificationsShellTests(unittest.TestCase):
    def run_notifications(
        self, mode: str, notifications: object, history: object = None
    ) -> dict[str, object]:
        with tempfile.TemporaryDirectory() as directory:
            fake_bin = Path(directory)
            fixture = fake_bin / "notifications.json"
            fixture.write_text(
                notifications
                if isinstance(notifications, str)
                else json.dumps(notifications),
                encoding="utf-8",
            )
            history_fixture = fake_bin / "history.json"
            history_fixture.write_text(
                "[]"
                if history is None
                else history
                if isinstance(history, str)
                else json.dumps(history),
                encoding="utf-8",
            )
            fake_makoctl = fake_bin / "makoctl"
            fake_makoctl.write_text(
                "#!/bin/sh\n"
                'case "$1" in\n'
                "  mode) printf '%s\\n' \"$FAKE_MODE\" ;;\n"
                '  list) cat "$FAKE_LIST" ;;\n'
                '  history) cat "$FAKE_HISTORY" ;;\n'
                "esac\n",
                encoding="utf-8",
            )
            fake_makoctl.chmod(0o755)
            env = os.environ.copy()
            env["PATH"] = f"{fake_bin}:{env['PATH']}"
            env["FAKE_MODE"] = mode
            env["FAKE_LIST"] = str(fixture)
            env["FAKE_HISTORY"] = str(history_fixture)
            result = subprocess.run(
                ["sh", str(SCRIPTS / "executable_notifications.sh")],
                check=True,
                capture_output=True,
                text=True,
                env=env,
            )
        return json.loads(result.stdout)

    @staticmethod
    def notification(
        notification_id: int,
        summary: str,
        *,
        app: str = "App",
        body: str = "",
        urgency: str = "normal",
    ) -> dict[str, object]:
        return {
            "id": notification_id,
            "app_name": app,
            "summary": summary,
            "body": body,
            "urgency": urgency,
        }

    def test_normal_mode_empty(self) -> None:
        payload = self.run_notifications("normal", [])
        self.assertEqual(payload["text"], "󰂚")
        self.assertEqual(payload["class"], "normal")
        self.assertIn("<b>Notifications</b>", str(payload["tooltip"]))
        self.assertIn("No notifications", str(payload["tooltip"]))

    def test_dnd_with_count(self) -> None:
        notifications = [
            self.notification(1, "One"),
            self.notification(2, "Two"),
            self.notification(3, "Three"),
        ]
        payload = self.run_notifications("dnd", notifications)
        self.assertEqual(payload["text"], "󰂛  3")
        self.assertEqual(payload["class"], ["dnd", "has-count"])
        tooltip = str(payload["tooltip"])
        self.assertIn("<b>Notifications (3)</b>", tooltip)
        self.assertIn("DND", tooltip)
        self.assertIn("Three", tooltip)
        self.assertIn("One", tooltip)

    def test_dnd_without_notifications(self) -> None:
        payload = self.run_notifications("dnd", [])
        self.assertEqual(payload["text"], "󰂛")
        self.assertEqual(payload["class"], ["dnd", "dnd-only"])
        self.assertIn("No notifications", str(payload["tooltip"]))

    def test_tooltip_limits_and_orders_latest_and_escapes(self) -> None:
        notifications = [
            self.notification(index, f"Item {index}") for index in range(1, 7)
        ]
        notifications.append(
            self.notification(
                7,
                "<b>Critical</b> & stuff",
                app="A&B",
                body="body\nline",
                urgency="critical",
            )
        )
        payload = self.run_notifications("normal", notifications)
        tooltip = str(payload["tooltip"])
        self.assertIn("<b>Notifications (7)</b>", tooltip)
        self.assertIn("&lt;b&gt;Critical&lt;/b&gt; &amp; stuff", tooltip)
        self.assertIn("A&amp;B", tooltip)
        self.assertIn("#fb4934", tooltip)
        self.assertIn("Item 6", tooltip)
        self.assertIn("Item 3", tooltip)
        self.assertNotIn("Item 2", tooltip)
        self.assertNotIn("Item 1", tooltip)
        self.assertIn("… and 2 more", tooltip)
        self.assertLess(tooltip.index("Critical"), tooltip.index("Item 6"))
        self.assertLess(tooltip.index("Item 6"), tooltip.index("Item 3"))

    def test_tooltip_includes_history(self) -> None:
        history = [
            self.notification(4, "Older"),
            self.notification(5, "Recent"),
        ]
        payload = self.run_notifications("normal", [], history)
        tooltip = str(payload["tooltip"])
        self.assertEqual(payload["text"], "󰂚")
        self.assertEqual(payload["class"], "normal")
        self.assertIn("Recent", tooltip)
        self.assertIn("Older", tooltip)
        self.assertLess(tooltip.index("Recent"), tooltip.index("Older"))
        self.assertIn("<b>Notifications (2)</b>", tooltip)

    def test_tooltip_combines_active_and_history(self) -> None:
        active = [self.notification(10, "Active newer")]
        history = [self.notification(9, "History older")]
        payload = self.run_notifications("normal", active, history)
        tooltip = str(payload["tooltip"])
        self.assertIn("Active newer", tooltip)
        self.assertIn("History older", tooltip)
        self.assertLess(tooltip.index("Active newer"), tooltip.index("History older"))

    def test_tooltip_deduplicates_active_and_history_by_id(self) -> None:
        active = [self.notification(2, "Active copy")]
        history = [
            self.notification(2, "History copy"),
            self.notification(1, "Older history"),
        ]
        payload = self.run_notifications("normal", active, history)
        tooltip = str(payload["tooltip"])
        self.assertIn("<b>Notifications (2)</b>", tooltip)
        self.assertIn("Active copy", tooltip)
        self.assertNotIn("History copy", tooltip)
        self.assertIn("Older history", tooltip)

    def test_tooltip_clips_body_to_200_characters(self) -> None:
        body = "x" * 250
        payload = self.run_notifications(
            "normal",
            [self.notification(1, "Long body", body=body)],
        )
        tooltip = str(payload["tooltip"])
        self.assertIn("x" * 200 + "…", tooltip)
        self.assertNotIn("x" * 201, tooltip)

    def test_invalid_mako_json_is_treated_as_empty(self) -> None:
        payload = self.run_notifications("normal", "not json")
        self.assertEqual(payload["text"], "󰂚")
        self.assertIn("No notifications", str(payload["tooltip"]))


if __name__ == "__main__":
    unittest.main()
