# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the sing-box rule management CLI."""

import contextlib
import importlib.machinery
import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_local" / "bin" / "executable_singboxctl"
loader = importlib.machinery.SourceFileLoader("singboxctl", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
singboxctl = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = singboxctl
loader.exec_module(singboxctl)


class TtyStdout(io.StringIO):
    def isatty(self) -> bool:
        return True


BASE = {
    "outbounds": [
        {"type": "direct", "tag": "direct"},
        {"type": "socks", "tag": "tor", "server": "127.0.0.1", "server_port": 9050},
    ],
    "route": {"final": "direct"},
}


def fake_install_command(
    command: list[str], *, capture_output: bool = False
) -> mock.Mock:
    result = mock.Mock(returncode=0, stdout="", stderr="")
    if command[:2] == ["install", "-d"]:
        Path(command[-1]).mkdir(parents=True, exist_ok=True)
    elif command[0] == "install":
        source, target = Path(command[-2]), Path(command[-1])
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(source.read_bytes())
    elif command[:2] == ["rm", "-f"]:
        Path(command[-1]).unlink(missing_ok=True)
    return result


class NormalizeTargetTests(unittest.TestCase):
    def test_domain(self) -> None:
        self.assertEqual(
            singboxctl.normalize_target("Example.COM."), ("example.com", False)
        )

    def test_wildcard_and_url(self) -> None:
        self.assertEqual(
            singboxctl.normalize_target("*.example.org"),
            ("example.org", False),
        )
        self.assertEqual(
            singboxctl.normalize_target("https://www.example.org/path"),
            ("www.example.org", False),
        )

    def test_ip_and_cidr(self) -> None:
        self.assertEqual(
            singboxctl.normalize_target("203.0.113.10"),
            ("203.0.113.10/32", True),
        )
        self.assertEqual(
            singboxctl.normalize_target("198.51.100.0/24"),
            ("198.51.100.0/24", True),
        )

    def test_invalid(self) -> None:
        with self.assertRaises(ValueError):
            singboxctl.normalize_target("bad domain")


class RulesParsingTests(unittest.TestCase):
    def test_parse_and_format_round_trip(self) -> None:
        text = "# comment\n\ntor example.org\ntor 203.0.113.10/32\ndirect example.net\n"
        rules = singboxctl.parse_rules(text)
        self.assertEqual(
            rules,
            [
                singboxctl.Rule("tor", "example.org", False),
                singboxctl.Rule("tor", "203.0.113.10/32", True),
                singboxctl.Rule("direct", "example.net", False),
            ],
        )
        self.assertEqual(singboxctl.parse_rules(singboxctl.rules_to_text(rules)), rules)

    def test_unknown_action_rejected(self) -> None:
        with self.assertRaises(ValueError):
            singboxctl.parse_rules("proxy example.com\n")


class RenderConfigTests(unittest.TestCase):
    def test_tor_and_direct_rules(self) -> None:
        rules = [
            singboxctl.Rule("tor", "example.com", False),
            singboxctl.Rule("tor", "203.0.113.10/32", True),
            singboxctl.Rule("direct", "example.net", False),
        ]
        config = singboxctl.render_config(BASE, rules)
        self.assertEqual(
            config["route"]["rules"],
            [
                {"action": "sniff", "sniffer": ["tls", "http", "quic"]},
                {"network": "udp", "domain_suffix": "example.com", "action": "reject"},
                {"outbound": "tor", "domain_suffix": "example.com"},
                {"network": "udp", "ip_cidr": "203.0.113.10/32", "action": "reject"},
                {"outbound": "tor", "ip_cidr": "203.0.113.10/32", "network": "tcp"},
                {"outbound": "direct", "domain_suffix": "example.net"},
            ],
        )

    def test_missing_outbound_rejected(self) -> None:
        with self.assertRaises(ValueError):
            singboxctl.render_config(
                {"outbounds": [{"type": "direct", "tag": "direct"}]}, []
            )


class DiffTests(unittest.TestCase):
    def test_diff_command_modes(self) -> None:
        command, env = singboxctl.diff_command(no_pager=False, pager=None, is_tty=True)
        self.assertEqual(command[1], "--paginate")
        self.assertIsNone(env)

        command, env = singboxctl.diff_command(no_pager=False, pager=None, is_tty=False)
        self.assertEqual(command[1], "--no-pager")
        self.assertIsNone(env)

        command, env = singboxctl.diff_command(no_pager=True, pager=None, is_tty=True)
        self.assertEqual(command[1], "--no-pager")
        self.assertIsNone(env)

        command, env = singboxctl.diff_command(
            no_pager=False, pager="cat", is_tty=False
        )
        self.assertEqual(command[1], "--paginate")
        self.assertEqual(env, {"GIT_PAGER": "cat"})

    def test_no_changes_does_not_run_git(self) -> None:
        stdout = io.StringIO()
        with (
            mock.patch.object(singboxctl.subprocess, "run") as run,
            contextlib.redirect_stdout(stdout),
        ):
            code = singboxctl.show_config_diff("same\n", "same\n")
        self.assertEqual(code, 0)
        self.assertEqual(stdout.getvalue(), "No changes.\n")
        run.assert_not_called()

    def test_show_diff_runs_git_with_pager(self) -> None:
        result = mock.Mock(returncode=1)
        with mock.patch.object(
            singboxctl.subprocess, "run", return_value=result
        ) as run:
            code = singboxctl.show_config_diff("old\n", "new\n", pager="cat")
        self.assertEqual(code, 0)
        run.assert_called_once()
        args, kwargs = run.call_args
        self.assertEqual(args[0][1], "--paginate")
        self.assertEqual(kwargs["env"]["GIT_PAGER"], "cat")

    def test_show_diff_failure_is_reported(self) -> None:
        result = mock.Mock(returncode=128)
        with (
            mock.patch.object(singboxctl.subprocess, "run", return_value=result),
            self.assertRaises(ValueError),
        ):
            singboxctl.show_config_diff("old\n", "new\n", no_pager=True)

    def test_show_diff_ignores_pipe_close(self) -> None:
        result = mock.Mock(returncode=-13)
        with mock.patch.object(singboxctl.subprocess, "run", return_value=result):
            self.assertEqual(
                singboxctl.show_config_diff("old\n", "new\n", no_pager=True), 0
            )


class FuzzelTests(unittest.TestCase):
    def test_fuzzel_input_passes_prompt_as_prompt_only_value(self) -> None:
        result = mock.Mock(returncode=0, stdout="example.com\n")
        with mock.patch.object(
            singboxctl.subprocess, "run", return_value=result
        ) as run:
            value = singboxctl.fuzzel_input(
                prompt="sing-box target ", placeholder="domain"
            )
        self.assertEqual(value, "example.com")
        command = run.call_args.args[0]
        self.assertIn("--prompt-only", command)
        index = command.index("--prompt-only")
        self.assertEqual(command[index + 1], "sing-box target ")
        self.assertNotIn("--prompt", command)

    def test_fuzzel_input_cancel_returns_none(self) -> None:
        result = mock.Mock(returncode=1, stdout="")
        with mock.patch.object(singboxctl.subprocess, "run", return_value=result):
            value = singboxctl.fuzzel_input(prompt="p", placeholder="h")
        self.assertIsNone(value)

    def test_fuzzel_select_uses_only_match(self) -> None:
        result = mock.Mock(returncode=0, stdout="example.com\n")
        with mock.patch.object(
            singboxctl.subprocess, "run", return_value=result
        ) as run:
            value = singboxctl.fuzzel_select(["example.com"], prompt="p")
        self.assertEqual(value, "example.com")
        self.assertIn("--only-match", run.call_args.args[0])


class PrivilegedTests(unittest.TestCase):
    def test_terminal_uses_plain_sudo(self) -> None:
        with (
            mock.patch.object(singboxctl.os, "geteuid", return_value=1000),
            mock.patch.object(singboxctl, "stdin_is_tty", return_value=True),
            mock.patch.object(singboxctl, "askpass_available", return_value=True),
        ):
            self.assertEqual(
                singboxctl.privileged(["install", "src", "dst"]),
                ["sudo", "install", "src", "dst"],
            )

    def test_non_terminal_uses_askpass(self) -> None:
        with (
            mock.patch.object(singboxctl.os, "geteuid", return_value=1000),
            mock.patch.object(singboxctl, "stdin_is_tty", return_value=False),
            mock.patch.object(singboxctl, "askpass_available", return_value=True),
        ):
            self.assertEqual(
                singboxctl.privileged(["install", "src", "dst"]),
                ["sudo", "-A", "install", "src", "dst"],
            )

    def test_non_terminal_without_askpass_uses_plain_sudo(self) -> None:
        with (
            mock.patch.object(singboxctl.os, "geteuid", return_value=1000),
            mock.patch.object(singboxctl, "stdin_is_tty", return_value=False),
            mock.patch.object(singboxctl, "askpass_available", return_value=False),
        ):
            self.assertEqual(
                singboxctl.privileged(["install", "src", "dst"]),
                ["sudo", "install", "src", "dst"],
            )


class CommandTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        root = Path(self.tempdir.name)
        self.rules = root / "rules.txt"
        self.base = root / "base.json"
        self.base.write_text(json.dumps(BASE), encoding="utf-8")
        self.env = mock.patch.dict(
            os.environ,
            {
                "SINGBOXCTL_RULES": str(self.rules),
                "SINGBOXCTL_BASE": str(self.base),
            },
        )
        self.env.start()
        self.addCleanup(self.env.stop)

    def run_main(self, *args: str) -> tuple[int, str]:
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            code = singboxctl.main(list(args))
        return code, stdout.getvalue()

    def test_add_prepends_and_keeps_order(self) -> None:
        self.assertEqual(
            self.run_main("add", "tor", "example.com", "example.org")[0], 0
        )
        self.assertEqual(self.run_main("add", "direct", "example.net")[0], 0)
        code, output = self.run_main("list")
        self.assertEqual(code, 0)
        self.assertEqual(
            output.splitlines(),
            ["direct example.net", "tor example.com", "tor example.org"],
        )

    def test_add_bottom_appends(self) -> None:
        self.run_main("add", "tor", "example.com")
        self.run_main("add", "tor", "example.org", "--bottom")
        _, output = self.run_main("list")
        self.assertEqual(output.splitlines(), ["tor example.com", "tor example.org"])

    def test_add_conflict_advises_set(self) -> None:
        self.run_main("add", "tor", "example.com")
        code, _ = self.run_main("add", "direct", "example.com")
        self.assertEqual(code, 1)

    def test_set_changes_in_place(self) -> None:
        self.run_main("add", "tor", "example.com")
        code, _ = self.run_main("set", "direct", "example.com")
        self.assertEqual(code, 0)
        _, output = self.run_main("list")
        self.assertEqual(output.splitlines(), ["direct example.com"])

    def test_rm_missing_aborts(self) -> None:
        self.run_main("add", "tor", "example.com")
        code, _ = self.run_main("rm", "example.com", "missing.com")
        self.assertEqual(code, 1)
        _, output = self.run_main("list")
        self.assertEqual(output.splitlines(), ["tor example.com"])

    def test_render_returns_json(self) -> None:
        self.run_main("add", "tor", "example.com")
        code, output = self.run_main("render")
        self.assertEqual(code, 0)
        self.assertEqual(len(json.loads(output)["route"]["rules"]), 3)

    def test_render_pages_with_bat_preferred(self) -> None:
        self.run_main("add", "tor", "example.com")
        expected = singboxctl.dump_config(
            singboxctl.render_config(singboxctl.load_base(), singboxctl.read_rules())
        )
        tty = TtyStdout()
        result = mock.Mock(returncode=0)

        def which(name: str) -> str | None:
            return "/usr/bin/bat" if name == "bat" else "/usr/bin/less"

        with (
            mock.patch.object(singboxctl, "check_config_text"),
            mock.patch.object(singboxctl.sys, "stdout", tty),
            mock.patch.object(
                singboxctl.shutil,
                "get_terminal_size",
                return_value=mock.Mock(columns=80, lines=2),
            ),
            mock.patch.object(singboxctl.shutil, "which", side_effect=which),
            mock.patch.object(singboxctl.subprocess, "run", return_value=result) as run,
        ):
            code = singboxctl.main(["render"])
        self.assertEqual(code, 0)
        run.assert_called_once()
        command = run.call_args.args[0]
        self.assertEqual(command[0], "/usr/bin/bat")
        self.assertIn("--language=json", command)
        self.assertIn("--file-name=config.json", command)
        self.assertIn("--wrap=never", command)
        self.assertIn("--paging=always", command)
        self.assertIn("less -RS -+F", command)
        self.assertEqual(run.call_args.kwargs["input"], expected)
        self.assertEqual(tty.getvalue(), "")

    def test_render_falls_back_to_less_without_bat(self) -> None:
        self.run_main("add", "tor", "example.com")
        expected = singboxctl.dump_config(
            singboxctl.render_config(singboxctl.load_base(), singboxctl.read_rules())
        )
        tty = TtyStdout()
        result = mock.Mock(returncode=0)

        def which(name: str) -> str | None:
            return "/usr/bin/less" if name == "less" else None

        with (
            mock.patch.object(singboxctl, "check_config_text"),
            mock.patch.object(singboxctl.sys, "stdout", tty),
            mock.patch.object(
                singboxctl.shutil,
                "get_terminal_size",
                return_value=mock.Mock(columns=80, lines=2),
            ),
            mock.patch.object(singboxctl.shutil, "which", side_effect=which),
            mock.patch.object(singboxctl.subprocess, "run", return_value=result) as run,
        ):
            code = singboxctl.main(["render"])
        self.assertEqual(code, 0)
        run.assert_called_once()
        self.assertEqual(run.call_args.args[0], ["/usr/bin/less", "-R", "-+F"])
        self.assertEqual(run.call_args.kwargs["input"], expected)

    def test_render_explicit_pager(self) -> None:
        self.run_main("add", "tor", "example.com")
        expected = singboxctl.dump_config(
            singboxctl.render_config(singboxctl.load_base(), singboxctl.read_rules())
        )
        result = mock.Mock(returncode=0)
        with (
            mock.patch.object(singboxctl, "check_config_text"),
            mock.patch.object(singboxctl.subprocess, "run", return_value=result) as run,
        ):
            code = singboxctl.main(["render", "--pager", "cat -n"])
        self.assertEqual(code, 0)
        run.assert_called_once()
        self.assertEqual(run.call_args.args[0], ["cat", "-n"])
        self.assertEqual(run.call_args.kwargs["input"], expected)

    def test_render_no_pager_and_fitting_output_print_directly(self) -> None:
        self.run_main("add", "tor", "example.com")
        expected = singboxctl.dump_config(
            singboxctl.render_config(singboxctl.load_base(), singboxctl.read_rules())
        )
        for extra, height in ((["--no-pager"], 2), ([], 100)):
            with self.subTest(extra=extra, height=height):
                tty = TtyStdout()
                with (
                    mock.patch.object(singboxctl, "check_config_text"),
                    mock.patch.object(singboxctl.sys, "stdout", tty),
                    mock.patch.object(
                        singboxctl.shutil,
                        "get_terminal_size",
                        return_value=mock.Mock(columns=80, lines=height),
                    ),
                    mock.patch.object(
                        singboxctl.shutil, "which", return_value="/usr/bin/less"
                    ),
                    mock.patch.object(singboxctl.subprocess, "run") as run,
                ):
                    code = singboxctl.main(["render", *extra])
                self.assertEqual(code, 0)
                run.assert_not_called()
                self.assertEqual(tty.getvalue(), expected)

    def test_apply_pager_flags_are_mutually_exclusive(self) -> None:
        parser = singboxctl.build_parser()
        self.assertEqual(
            parser.parse_args(["apply", "--dry-run", "--pager=cat"]).pager, "cat"
        )
        self.assertTrue(
            parser.parse_args(["apply", "--dry-run", "--no-pager"]).no_pager
        )
        self.assertEqual(parser.parse_args(["render", "--pager=bat"]).pager, "bat")
        self.assertTrue(parser.parse_args(["render", "--no-pager"]).no_pager)
        with self.assertRaises(SystemExit):
            parser.parse_args(["apply", "--dry-run", "--no-pager", "--pager=cat"])
        with self.assertRaises(SystemExit):
            parser.parse_args(["render", "--no-pager", "--pager=cat"])

    def test_help_descriptions_start_with_capital(self) -> None:
        for argv in (["--help"], ["render", "--help"], ["add", "--help"]):
            stdout = io.StringIO()
            with (
                self.subTest(argv=argv),
                contextlib.redirect_stdout(stdout),
                self.assertRaises(SystemExit),
            ):
                singboxctl.main(argv)
            text = stdout.getvalue()
            self.assertIn("Show this help message and exit", text)
            self.assertNotIn("show this help message and exit", text)

    def test_menu_closed_returns_zero(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl, "fuzzel_select", side_effect=singboxctl.MenuClosed
            ),
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)

    def test_menu_add_rule_flow(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=[
                    "View rules",
                    "Add rule",
                    "tor",
                    "Back",
                    singboxctl.MenuClosed(),
                ],
            ) as select,
            mock.patch.object(singboxctl, "fuzzel_input", return_value="example.com"),
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        self.assertEqual(select.call_args_list[1].args[0], ["Add rule"])
        self.assertEqual(select.call_args_list[2].args[0], ["tor", "direct"])
        rules = singboxctl.read_rules(self.rules)
        self.assertEqual(rules, [singboxctl.Rule("tor", "example.com", False)])
        notify.assert_called_once_with(
            "sing-box", "Rules changed, config not applied", "low", 3000
        )

    def test_menu_add_escape_returns_to_main(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=[
                    "View rules",
                    "Add rule",
                    singboxctl.MenuClosed(),
                    singboxctl.MenuClosed(),
                ],
            ) as select,
            mock.patch.object(singboxctl, "notify"),
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        self.assertEqual(select.call_args_list[2].args[0], ["tor", "direct"])

    def test_menu_view_rules_escape_returns_to_main(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=[
                    "View rules",
                    singboxctl.MenuClosed(),
                    singboxctl.MenuClosed(),
                ],
            ) as select,
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        self.assertEqual(select.call_args_list[1].args[0], ["Add rule"])

    def test_menu_view_rules_select_rule_and_switch_outbound(self) -> None:
        self.run_main("add", "tor", "example.com")
        with (
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=[
                    "001  tor  example.com",
                    "Switch to direct",
                    "Back",
                ],
            ) as select,
            mock.patch.object(singboxctl, "notify"),
        ):
            result = singboxctl.menu_view_rules_flow()
        self.assertEqual(result, "back")
        self.assertEqual(
            select.call_args_list[0].args[0],
            ["Add rule", "001  tor  example.com"],
        )
        self.assertEqual(
            select.call_args_list[1].args[0],
            ["Switch to direct", "Remove rule", "Move to top"],
        )
        self.assertEqual(
            singboxctl.read_rules(self.rules),
            [singboxctl.Rule("direct", "example.com", False)],
        )

    def test_menu_view_rules_remove_rule(self) -> None:
        self.run_main("add", "tor", "example.com")
        self.run_main("add", "tor", "example.org")
        with (
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["002  tor  example.com", "Remove rule", "Back"],
            ),
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            result = singboxctl.menu_view_rules_flow()
        self.assertEqual(result, "back")
        self.assertEqual(
            singboxctl.read_rules(self.rules),
            [singboxctl.Rule("tor", "example.org", False)],
        )
        notify.assert_called_once_with(
            "sing-box", "Rules changed, config not applied", "low", 3000
        )

    def test_menu_view_rules_move_to_top(self) -> None:
        self.run_main("add", "tor", "example.com")
        self.run_main("add", "tor", "example.org")
        with (
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["002  tor  example.com", "Move to top", "Back"],
            ),
            mock.patch.object(singboxctl, "notify"),
        ):
            result = singboxctl.menu_view_rules_flow()
        self.assertEqual(result, "back")
        self.assertEqual(
            singboxctl.read_rules(self.rules),
            [
                singboxctl.Rule("tor", "example.com", False),
                singboxctl.Rule("tor", "example.org", False),
            ],
        )

    def test_menu_view_rules_move_top_notifies(self) -> None:
        self.run_main("add", "tor", "example.com")
        with (
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=[
                    "001  tor  example.com",
                    "Move to top",
                    singboxctl.MenuClosed(),
                ],
            ) as select,
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            self.assertEqual(singboxctl.menu_view_rules_flow(), "back")
        self.assertEqual(
            select.call_args_list[2].args[0],
            ["Add rule", "001  tor  example.com"],
        )
        notify.assert_called_once_with("sing-box", "Rule already at top", "low", 3000)

    def test_menu_view_rules_action_escape_returns_to_rules_list(self) -> None:
        self.run_main("add", "tor", "example.com")
        with (
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=[
                    "001  tor  example.com",
                    singboxctl.MenuClosed(),
                    "001  tor  example.com",
                    "Switch to direct",
                    "Back",
                ],
            ) as select,
            mock.patch.object(singboxctl, "notify"),
        ):
            self.assertEqual(singboxctl.menu_view_rules_flow(), "back")
        self.assertEqual(
            select.call_args_list[2].args[0],
            ["Add rule", "001  tor  example.com"],
        )
        self.assertEqual(
            singboxctl.read_rules(self.rules),
            [singboxctl.Rule("direct", "example.com", False)],
        )

    def test_menu_apply_is_terminal_action(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl, "fuzzel_select", return_value="Apply changes"
            ) as select,
            mock.patch.object(singboxctl, "menu_apply") as apply,
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        apply.assert_called_once_with()
        select.assert_called_once()
        args, _kwargs = select.call_args
        self.assertEqual(
            args[0],
            ["View rules", "Show diff", "Apply changes", "View config"],
        )

    def test_menu_apply_now_is_terminal_action(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["View rules", "Add rule", "tor", "Apply now"],
            ) as select,
            mock.patch.object(singboxctl, "fuzzel_input", return_value="example.com"),
            mock.patch.object(singboxctl, "menu_apply") as apply,
            mock.patch.object(singboxctl, "notify"),
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        apply.assert_called_once_with()
        self.assertEqual(select.call_count, 4)

    def test_menu_apply_notifications(self) -> None:
        with (
            mock.patch.object(
                singboxctl,
                "apply_changes",
                return_value="Installed /etc/sing-box/config.json (0 rules).",
            ) as apply_changes,
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            self.assertTrue(singboxctl.menu_apply())
        apply_changes.assert_called_once_with()
        notify.assert_called_once_with(
            "sing-box", "Installed /etc/sing-box/config.json (0 rules)."
        )

    def test_menu_apply_already_applied(self) -> None:
        with (
            mock.patch.object(
                singboxctl,
                "apply_changes",
                return_value="Already up to date: /etc/sing-box/config.json.",
            ),
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            self.assertTrue(singboxctl.menu_apply())
        notify.assert_called_once_with("sing-box", "Already applied", "low", 3000)

    def test_menu_apply_failure_notification(self) -> None:
        with (
            mock.patch.object(singboxctl, "apply_changes", side_effect=OSError("boom")),
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            self.assertFalse(singboxctl.menu_apply())
        notify.assert_called_once_with(
            "sing-box apply failed", "boom", "critical", 6000
        )

    def test_offer_apply_failure_returns_back(self) -> None:
        with (
            mock.patch.object(singboxctl, "fuzzel_select", return_value="Apply now"),
            mock.patch.object(singboxctl, "menu_apply", return_value=False),
        ):
            self.assertEqual(singboxctl.offer_apply(), "back")

    def test_restore_config_removes_new_file(self) -> None:
        destination = Path(self.tempdir.name) / "new-config.json"
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda cmd: cmd),
            mock.patch.object(
                singboxctl, "run_checked", return_value=result
            ) as run_checked,
        ):
            singboxctl.restore_config(destination, None, existed_before=False)
        run_checked.assert_called_once_with(
            ["rm", "-f", str(destination)], capture_output=True
        )

    def test_restore_config_reports_failure(self) -> None:
        destination = Path(self.tempdir.name) / "new-config.json"
        result = mock.Mock(returncode=1, stdout="", stderr="permission denied")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda cmd: cmd),
            mock.patch.object(singboxctl, "run_checked", return_value=result),
            self.assertRaisesRegex(ValueError, "cannot remove"),
        ):
            singboxctl.restore_config(destination, None, existed_before=False)

    def test_restore_config_reports_unavailable_previous(self) -> None:
        destination = Path(self.tempdir.name) / "config.json"
        with (
            mock.patch.object(singboxctl, "run_checked") as run_checked,
            self.assertRaisesRegex(ValueError, "previous content unavailable"),
        ):
            singboxctl.restore_config(destination, None, existed_before=True)
        run_checked.assert_not_called()

    def test_notify_uses_sing_box_identity(self) -> None:
        result = mock.Mock(returncode=0)
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/notify-send"
            ),
            mock.patch.object(singboxctl.subprocess, "run", return_value=result) as run,
        ):
            singboxctl.notify("sing-box", "Installed config")
        command = run.call_args.args[0]
        self.assertEqual(command[command.index("-a") + 1], "sing-box")
        self.assertIn("string:x-dunst-stack-tag:sing-box", command)
        self.assertEqual(command[-2:], ["sing-box", "Installed config"])

    def test_open_terminal_falls_back(self) -> None:
        failed = mock.Mock(returncode=1)
        succeeded = mock.Mock(returncode=0)
        with (
            mock.patch.object(
                singboxctl,
                "terminal_command_prefixes",
                return_value=[["footclient"], ["foot"]],
            ),
            mock.patch.object(
                singboxctl.subprocess, "run", side_effect=[failed, succeeded]
            ) as run,
        ):
            self.assertTrue(singboxctl.open_terminal("title", ["cmd"]))
        self.assertEqual(run.call_count, 2)
        self.assertEqual(run.call_args_list[1].args[0], ["foot", "-T", "title", "cmd"])

    def test_show_diff_no_changes_notifies(self) -> None:
        with (
            mock.patch.object(singboxctl, "config_is_applied", return_value=True),
            mock.patch.object(singboxctl, "open_terminal") as open_terminal,
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            singboxctl.menu_show_diff()
        open_terminal.assert_not_called()
        notify.assert_called_once_with("sing-box", "No changes", "low", 3000)

    def test_show_diff_opens_terminal_with_pager(self) -> None:
        with (
            mock.patch.object(singboxctl, "config_is_applied", return_value=False),
            mock.patch.object(singboxctl, "open_terminal") as open_terminal,
        ):
            singboxctl.menu_show_diff()
        open_terminal.assert_called_once_with(
            "sing-box diff",
            [
                "env",
                "DELTA_PAGER=less -R -+F",
                str(Path(singboxctl.__file__).resolve()),
                "apply",
                "--dry-run",
            ],
        )

    def test_menu_show_diff_returns_to_menu(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["Show diff", singboxctl.MenuClosed()],
            ) as select,
            mock.patch.object(singboxctl, "menu_show_diff") as show_diff,
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        show_diff.assert_called_once()
        self.assertEqual(select.call_count, 2)

    def test_menu_view_config_opens_terminal(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["View config", singboxctl.MenuClosed()],
            ) as select,
            mock.patch.object(singboxctl, "open_terminal") as open_terminal,
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        self.assertEqual(select.call_count, 2)
        title, command = open_terminal.call_args.args
        self.assertEqual(title, "sing-box config")
        self.assertEqual(command[:3], ["sh", "-c", command[2]])
        self.assertIn("| bat --language=json", command[2])
        self.assertIn("--wrap=never", command[2])
        self.assertIn("--paging=always", command[2])
        self.assertIn('--pager "less -RS -+F"', command[2])

    def test_menu_view_config_falls_back_to_less(self) -> None:
        with (
            mock.patch.object(singboxctl.shutil, "which", return_value=None),
            mock.patch.object(singboxctl, "open_terminal") as open_terminal,
        ):
            singboxctl.menu_view_config()
        self.assertIn("| less -RS -+F", open_terminal.call_args.args[1][2])


class ApplyTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        root = Path(self.tempdir.name)
        self.rules = root / "rules.txt"
        self.base = root / "base.json"
        self.destination = root / "config.json"
        self.rules.write_text("tor example.com\n", encoding="utf-8")
        self.base.write_text(json.dumps(BASE), encoding="utf-8")
        self.env = mock.patch.dict(
            os.environ,
            {
                "SINGBOXCTL_RULES": str(self.rules),
                "SINGBOXCTL_BASE": str(self.base),
                "SINGBOXCTL_DEST": str(self.destination),
            },
        )
        self.env.start()
        self.addCleanup(self.env.stop)
        self.config = singboxctl.render_config(
            singboxctl.load_base(), singboxctl.read_rules()
        )
        self.text = singboxctl.dump_config(self.config)

    def test_apply_changes_skips_active_service_when_unchanged(self) -> None:
        self.destination.write_text(self.text, encoding="utf-8")
        with (
            mock.patch.object(singboxctl, "service_is_active", return_value=True),
            mock.patch.object(singboxctl, "install_config") as install,
            mock.patch.object(singboxctl, "apply_service") as apply_service,
        ):
            message = singboxctl.apply_changes()
        self.assertEqual(message, f"Already up to date: {self.destination}.")
        install.assert_not_called()
        apply_service.assert_not_called()

    def test_apply_changes_starts_inactive_service_when_unchanged(self) -> None:
        self.destination.write_text(self.text, encoding="utf-8")
        with (
            mock.patch.object(singboxctl, "service_is_active", return_value=False),
            mock.patch.object(singboxctl, "install_config") as install,
            mock.patch.object(singboxctl, "apply_service") as apply_service,
        ):
            message = singboxctl.apply_changes()
        self.assertEqual(message, "Started sing-box.")
        install.assert_not_called()
        apply_service.assert_called_once_with(was_active=False)

    def test_apply_changes_installs_changed_config(self) -> None:
        self.destination.write_text('{"old": true}\n', encoding="utf-8")
        with mock.patch.object(singboxctl, "install_config") as install:
            message = singboxctl.apply_changes()
        self.assertEqual(message, f"Installed {self.destination} (1 rules).")
        install.assert_called_once_with(
            self.text, self.destination, reload_service=True
        )

    def test_install_config_writes_config_file(self) -> None:
        with (
            mock.patch.object(singboxctl, "service_is_active", return_value=True),
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(
                singboxctl, "run_checked", side_effect=fake_install_command
            ),
            mock.patch.object(singboxctl, "apply_service") as apply_service,
        ):
            singboxctl.install_config(self.text, self.destination)
        self.assertEqual(self.destination.read_text(encoding="utf-8"), self.text)
        apply_service.assert_called_once_with(True)

    def test_install_config_restores_previous_file_on_reload_failure(self) -> None:
        self.destination.write_text('{"old": true}\n', encoding="utf-8")
        with (
            mock.patch.object(singboxctl, "service_is_active", return_value=True),
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(
                singboxctl, "run_checked", side_effect=fake_install_command
            ),
            mock.patch.object(
                singboxctl,
                "apply_service",
                side_effect=ValueError("reload failed"),
            ),
            self.assertRaisesRegex(ValueError, "reload failed"),
        ):
            singboxctl.install_config(self.text, self.destination)
        self.assertEqual(
            self.destination.read_text(encoding="utf-8"), '{"old": true}\n'
        )

    def test_restore_config_restores_previous_content(self) -> None:
        self.destination.write_text('{"new": true}\n', encoding="utf-8")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(
                singboxctl, "run_checked", side_effect=fake_install_command
            ),
        ):
            singboxctl.restore_config(
                self.destination, b'{"old": true}\n', existed_before=True
            )
        self.assertEqual(
            self.destination.read_text(encoding="utf-8"), '{"old": true}\n'
        )

    def test_apply_changes_no_restart(self) -> None:
        self.destination.write_text('{"old": true}\n', encoding="utf-8")
        with mock.patch.object(singboxctl, "install_config") as install:
            singboxctl.apply_changes(no_restart=True)
        install.assert_called_once_with(
            self.text, self.destination, reload_service=False
        )

    def test_command_apply_prints_apply_changes_message(self) -> None:
        stdout = io.StringIO()
        with (
            mock.patch.object(
                singboxctl, "apply_changes", return_value="Installed config."
            ) as apply_changes,
            contextlib.redirect_stdout(stdout),
        ):
            code = singboxctl.main(["apply"])
        self.assertEqual(code, 0)
        self.assertEqual(stdout.getvalue(), "Installed config.\n")
        apply_changes.assert_called_once_with(no_restart=False)

    def test_install_config_reloads_active_service(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "check_config_text"),
            mock.patch.object(singboxctl, "service_is_active", return_value=True),
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=result),
            mock.patch.object(singboxctl, "apply_service") as apply_service,
            mock.patch.object(singboxctl, "restore_config") as restore_config,
            mock.patch.object(singboxctl, "restore_service") as restore_service,
        ):
            singboxctl.install_config(self.text, self.destination)
        apply_service.assert_called_once_with(True)
        restore_config.assert_not_called()
        restore_service.assert_not_called()

    def test_install_config_rolls_back_on_reload_failure(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "check_config_text"),
            mock.patch.object(singboxctl, "service_is_active", return_value=True),
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=result),
            mock.patch.object(
                singboxctl, "apply_service", side_effect=ValueError("reload failed")
            ),
            mock.patch.object(singboxctl, "restore_config") as restore_config,
            mock.patch.object(singboxctl, "restore_service") as restore_service,
            self.assertRaises(ValueError),
        ):
            singboxctl.install_config(self.text, self.destination)
        restore_config.assert_called_once_with(self.destination, None, False)
        restore_service.assert_called_once_with(True)

    def test_install_config_no_restart_skips_service(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "check_config_text"),
            mock.patch.object(singboxctl, "service_is_active") as service_active,
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=result),
            mock.patch.object(singboxctl, "apply_service") as apply_service,
        ):
            singboxctl.install_config(self.text, self.destination, reload_service=False)
        service_active.assert_not_called()
        apply_service.assert_not_called()

    def test_apply_service_reloads_active_service(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=result) as run,
            mock.patch.object(singboxctl, "wait_for_active", return_value=True),
        ):
            singboxctl.apply_service(was_active=True)
        run.assert_called_once_with(
            ["systemctl", "reload", "sing-box"], capture_output=True
        )

    def test_apply_service_starts_inactive_service(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=result) as run,
            mock.patch.object(singboxctl, "wait_for_active", return_value=True),
        ):
            singboxctl.apply_service(was_active=False)
        run.assert_called_once_with(
            ["systemctl", "start", "sing-box"], capture_output=True
        )

    def test_apply_service_failure_raises_with_hint(self) -> None:
        result = mock.Mock(returncode=1, stdout="", stderr="no ExecReload")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=result),
            mock.patch.object(singboxctl, "wait_for_active"),
            self.assertRaisesRegex(ValueError, "ExecReload"),
        ):
            singboxctl.apply_service(was_active=True)

    def test_restore_service_reloads_or_restarts(self) -> None:
        failed = mock.Mock(returncode=1, stdout="", stderr="")
        succeeded = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(
                singboxctl, "run_checked", side_effect=[failed, succeeded]
            ) as run,
        ):
            singboxctl.restore_service(was_active=True)
        self.assertEqual(
            [call.args[0] for call in run.call_args_list],
            [
                ["systemctl", "reload", "sing-box"],
                ["systemctl", "restart", "sing-box"],
            ],
        )

    def test_restore_service_reports_fallback_failure(self) -> None:
        failed = mock.Mock(returncode=1, stdout="", stderr="restart failed")
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=failed) as run,
            self.assertRaisesRegex(ValueError, "cannot restore sing-box"),
        ):
            singboxctl.restore_service(was_active=True)
        self.assertEqual(run.call_count, 2)

    def test_install_config_reports_rollback_failure(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(singboxctl, "check_config_text"),
            mock.patch.object(singboxctl, "service_is_active", return_value=True),
            mock.patch.object(singboxctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(singboxctl, "run_checked", return_value=result),
            mock.patch.object(
                singboxctl, "apply_service", side_effect=ValueError("reload failed")
            ),
            mock.patch.object(
                singboxctl,
                "restore_config",
                side_effect=ValueError("rollback failed"),
            ),
            mock.patch.object(singboxctl, "restore_service") as restore_service,
            self.assertRaisesRegex(ValueError, "rollback failed") as caught,
        ):
            singboxctl.install_config(self.text, self.destination)
        self.assertIn("reload failed", str(caught.exception))
        restore_service.assert_called_once_with(True)


if __name__ == "__main__":
    unittest.main()
