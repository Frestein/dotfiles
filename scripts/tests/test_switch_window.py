# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the Hyprland fuzzel window switcher."""

import importlib.machinery
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = (
    REPO_ROOT
    / "home"
    / "dot_config"
    / "hypr"
    / "scripts"
    / "fuzzel"
    / "executable_switch-window.py"
)
loader = importlib.machinery.SourceFileLoader("switch_window", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
sw = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = sw
loader.exec_module(sw)


def write_desktop(directory: Path, filename: str, content: str) -> None:
    (directory / filename).write_text(content, encoding="utf-8")


class DesktopIconTests(unittest.TestCase):
    def test_resolves_desktop_ids_stems_and_titles(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            write_desktop(
                directory,
                "org.telegram.desktop.desktop",
                "[Desktop Entry]\nName=Telegram\nIcon=org.telegram.desktop\n",
            )
            write_desktop(
                directory,
                "footclient.desktop",
                "[Desktop Entry]\nName=Foot Client\nIcon=foot\n",
            )
            write_desktop(
                directory,
                "GoofCord.desktop",
                "[Desktop Entry]\nName=GoofCord\n"
                "StartupWMClass=GoofCord\nIcon=goofcord\n",
            )
            write_desktop(
                directory,
                "War Thunder.desktop",
                "[Desktop Entry]\nName=War Thunder\nIcon=steam_icon_236390\n",
            )
            icons = sw.build_icon_index([directory])

            self.assertEqual(
                icons.resolve("org.telegram.desktop", "Telegram"),
                "org.telegram.desktop,application-x-executable",
            )
            self.assertEqual(
                icons.resolve("footclient", "Foot"),
                "foot,application-x-executable",
            )
            self.assertEqual(
                icons.resolve("GoofCord", "GoofCord"),
                "goofcord,application-x-executable",
            )
            self.assertEqual(
                icons.resolve("disco.exe", "War Thunder"),
                "steam_icon_236390,application-x-executable",
            )
            self.assertEqual(
                icons.resolve("disco.exe", "Unknown game"),
                "application-x-executable",
            )

    def test_user_desktop_entry_overrides_system_one(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            system = root / "system"
            user = root / "user"
            system.mkdir()
            user.mkdir()
            write_desktop(
                system,
                "foo.desktop",
                "[Desktop Entry]\nIcon=system-icon\n",
            )
            write_desktop(
                user,
                "foo.desktop",
                "[Desktop Entry]\nIcon=user-icon\n",
            )
            icons = sw.build_icon_index([user, system])
            self.assertEqual(
                icons.resolve("foo", "Foo"),
                "user-icon,application-x-executable",
            )

    def test_parse_ignores_other_sections_and_localized_names(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            path = directory / "app.desktop"
            write_desktop(
                directory,
                "app.desktop",
                "# comment\n[Desktop Entry]\nName[ru]=Приложение\n"
                "Name=App\nIcon=app-icon\nStartupWMClass=AppClass\n"
                "[Desktop Action New]\nName=Wrong\nIcon=wrong\n",
            )
            self.assertEqual(
                sw.parse_desktop_file(path),
                ("App", "AppClass", "app-icon"),
            )


class WindowListTests(unittest.TestCase):
    def setUp(self) -> None:
        self.icons = mock.Mock()
        self.icons.resolve.side_effect = lambda window_class, title: (
            f"{window_class}:{title}"
        )

    def test_collect_sorts_and_sanitizes_fields(self) -> None:
        clients = [
            {
                "address": "0xsp",
                "monitor": 0,
                "class": "Music",
                "title": "Player",
                "workspace": {"id": -99, "name": "special:music"},
            },
            {
                "address": "0x10",
                "monitor": 0,
                "class": "EmptyClass",
                "title": "",
                "workspace": {"id": 10, "name": "10"},
            },
            {
                "address": "0x2",
                "monitor": 0,
                "class": "App",
                "title": "  Foo\tbar\nbaz  ",
                "workspace": {"id": 2, "name": "2"},
            },
            {
                "address": "0xhidden",
                "monitor": -1,
                "class": "Hidden",
                "title": "Hidden",
                "workspace": {"id": 1, "name": "1"},
            },
        ]
        entries = sw.collect_windows(clients, "0x10", self.icons)
        self.assertEqual([entry.address for entry in entries], ["0x2", "0x10", "0xsp"])
        self.assertEqual(entries[0].title, "Foo bar baz")
        self.assertEqual(entries[1].title, "EmptyClass")
        self.assertEqual(entries[1].display_workspace, "10 [focused]")
        self.assertEqual(entries[2].workspace, "special:music")

    def test_fuzzel_input_uses_icon_protocol_and_tabs(self) -> None:
        entry = sw.WindowEntry(
            address="0xabc",
            workspace="2",
            display_workspace="2 [focused]",
            title="Title",
            icon="firefox,application-x-executable",
        )
        payload = sw.build_fuzzel_input([entry])
        self.assertEqual(
            payload,
            "0xabc\t2\t2 [focused]\tTitle\0icon\x1ffirefox,application-x-executable\n",
        )


class FuzzelTests(unittest.TestCase):
    def setUp(self) -> None:
        self.entries = [
            sw.WindowEntry(
                address="0xabc",
                workspace="2",
                display_workspace="2",
                title="Title",
                icon="icon",
            )
        ]

    def test_choose_window_accepts_address_and_matches_displayed_fields(self) -> None:
        fake_run = mock.Mock(
            return_value=SimpleNamespace(returncode=0, stdout="0xabc\n")
        )
        with mock.patch.object(sw.subprocess, "run", fake_run):
            self.assertEqual(sw.choose_window(self.entries), "0xabc")
        args = fake_run.call_args.args[0]
        self.assertIn("--with-nth={3} {4}", args)
        self.assertIn("--accept-nth=1", args)
        self.assertNotIn("--match-nth=2", args)

    def test_choose_window_returns_none_on_cancel(self) -> None:
        fake_run = mock.Mock(return_value=SimpleNamespace(returncode=1, stdout=""))
        with mock.patch.object(sw.subprocess, "run", fake_run):
            self.assertIsNone(sw.choose_window(self.entries))


class FocusWindowTests(unittest.TestCase):
    def test_focuses_selected_window_without_other_fullscreen(self) -> None:
        calls: list[str] = []
        selected = {"address": "0x2", "workspace": {"name": "1"}, "fullscreen": 0}
        clients = [selected]
        sw.focus_window(selected, clients, dispatch_fn=calls.append)
        self.assertEqual(calls, [sw.focus_expression("0x2")])

    def test_disables_other_fullscreen_window_before_focusing_selected(self) -> None:
        calls: list[str] = []
        selected = {"address": "0x2", "workspace": {"name": "1"}, "fullscreen": 0}
        fullscreen = {
            "address": "0x1",
            "workspace": {"name": "1"},
            "fullscreen": 1,
        }
        sw.focus_window(selected, [selected, fullscreen], dispatch_fn=calls.append)
        self.assertEqual(
            calls,
            [
                sw.focus_expression("0x1"),
                'hl.dsp.window.fullscreen({ action = "disable" })',
                sw.focus_expression("0x2"),
            ],
        )

    def test_does_not_toggle_fullscreen_when_selecting_fullscreen_window(self) -> None:
        calls: list[str] = []
        selected = {"address": "0x1", "workspace": {"name": "1"}, "fullscreen": 1}
        sw.focus_window(selected, [selected], dispatch_fn=calls.append)
        self.assertEqual(calls, [sw.focus_expression("0x1")])

    def test_ignores_fullscreen_window_on_other_workspace(self) -> None:
        calls: list[str] = []
        selected = {"address": "0x2", "workspace": {"name": "2"}, "fullscreen": 0}
        fullscreen = {
            "address": "0x1",
            "workspace": {"name": "1"},
            "fullscreen": 1,
        }
        sw.focus_window(selected, [selected, fullscreen], dispatch_fn=calls.append)
        self.assertEqual(calls, [sw.focus_expression("0x2")])


class HyprctlPairTests(unittest.TestCase):
    def test_runs_commands_in_parallel_and_parses_json(self) -> None:
        first = mock.Mock()
        first.communicate.return_value = ("[]\n", "")
        first.returncode = 0
        second = mock.Mock()
        second.communicate.return_value = ('{"address":"0x2"}\n', "")
        second.returncode = 0
        with mock.patch.object(
            sw.subprocess, "Popen", side_effect=[first, second]
        ) as popen:
            clients, active = sw.run_hyprctl_json_pair(("clients", "activewindow"))
        self.assertEqual(clients, [])
        self.assertEqual(active, {"address": "0x2"})
        self.assertEqual(
            [call.args[0] for call in popen.call_args_list],
            [["hyprctl", "-j", "clients"], ["hyprctl", "-j", "activewindow"]],
        )

    def test_failure_stops_remaining_process(self) -> None:
        first = mock.Mock()
        first.communicate.return_value = ("", "boom")
        first.returncode = 1
        second = mock.Mock()
        second.poll.return_value = None
        with (
            mock.patch.object(sw.subprocess, "Popen", side_effect=[first, second]),
            self.assertRaises(RuntimeError),
        ):
            sw.run_hyprctl_json_pair(("clients", "activewindow"))
        second.kill.assert_called_once()
        second.wait.assert_called_once()


class MainTests(unittest.TestCase):
    def test_main_focuses_selected_window(self) -> None:
        clients = [
            {
                "address": "0x2",
                "monitor": 0,
                "class": "App",
                "title": "Title",
                "workspace": {"id": 2, "name": "2"},
            }
        ]
        with (
            mock.patch.object(
                sw,
                "run_hyprctl_json_pair",
                return_value=(clients, {"address": "0x2"}),
            ),
            mock.patch.object(sw, "build_icon_index", return_value=sw.IconIndex()),
            mock.patch.object(sw, "choose_window", return_value="0x2"),
            mock.patch.object(sw, "focus_window") as focus_window,
        ):
            self.assertEqual(sw.main(), 0)
        focus_window.assert_called_once()
        self.assertEqual(focus_window.call_args.args[0]["address"], "0x2")

    def test_main_cancel_does_not_focus(self) -> None:
        clients = [
            {
                "address": "0x2",
                "monitor": 0,
                "class": "App",
                "title": "Title",
                "workspace": {"id": 2, "name": "2"},
            }
        ]
        with (
            mock.patch.object(
                sw,
                "run_hyprctl_json_pair",
                return_value=(clients, {"address": "0x2"}),
            ),
            mock.patch.object(sw, "build_icon_index", return_value=sw.IconIndex()),
            mock.patch.object(sw, "choose_window", return_value=None),
            mock.patch.object(sw, "focus_window") as focus_window,
        ):
            self.assertEqual(sw.main(), 0)
        focus_window.assert_not_called()


if __name__ == "__main__":
    unittest.main()
