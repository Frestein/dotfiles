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

BASE = {
    "outbounds": [
        {"type": "direct", "tag": "direct"},
        {"type": "socks", "tag": "tor", "server": "127.0.0.1", "server_port": 9050},
    ],
    "route": {"final": "direct"},
}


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

    def test_apply_pager_flags_are_mutually_exclusive(self) -> None:
        parser = singboxctl.build_parser()
        self.assertEqual(
            parser.parse_args(["apply", "--dry-run", "--pager=cat"]).pager, "cat"
        )
        self.assertTrue(
            parser.parse_args(["apply", "--dry-run", "--no-pager"]).no_pager
        )
        with self.assertRaises(SystemExit):
            parser.parse_args(["apply", "--dry-run", "--no-pager", "--pager=cat"])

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
                    "Add rule",
                    "tor",
                    "Back",
                    singboxctl.MenuClosed(),
                ],
            ),
            mock.patch.object(singboxctl, "fuzzel_input", return_value="example.com"),
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        rules = singboxctl.read_rules(self.rules)
        self.assertEqual(rules, [singboxctl.Rule("tor", "example.com", False)])
        notify.assert_called_once_with(
            "sing-box", "Rules changed, config not applied", "low", 3000
        )

    def test_menu_add_back_returns_to_main(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["Add rule", "Back", singboxctl.MenuClosed()],
            ) as select,
            mock.patch.object(singboxctl, "notify"),
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        self.assertEqual(select.call_count, 3)
        self.assertEqual(select.call_args_list[1].args[0], ["tor", "direct", "Back"])

    def test_menu_edit_back_is_at_top(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["Edit rule", "Back", singboxctl.MenuClosed()],
            ) as select,
            mock.patch.object(
                singboxctl,
                "read_rules",
                return_value=[singboxctl.Rule("tor", "example.com", False)],
            ),
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        edit_items = select.call_args_list[1].args[0]
        self.assertEqual(edit_items[0], "Back")
        self.assertEqual(edit_items[1], "001  tor  example.com")

    def test_menu_edit_action_back_returns_to_rule_list(self) -> None:
        rules = [singboxctl.Rule("tor", "example.com", False)]
        with (
            mock.patch.object(singboxctl, "read_rules", return_value=rules),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["001  tor  example.com", "Back", "Back"],
            ) as select,
        ):
            result = singboxctl.menu_edit_flow()
        self.assertEqual(result, "back")
        self.assertEqual(select.call_count, 3)
        self.assertEqual(
            select.call_args_list[1].args[0],
            ["Switch to direct", "Remove rule", "Move to top", "Back"],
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
            ["Add rule", "Edit rule", "Show diff", "Apply changes", "View config"],
        )

    def test_menu_apply_now_is_terminal_action(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                singboxctl,
                "fuzzel_select",
                side_effect=["Add rule", "tor", "Apply now"],
            ) as select,
            mock.patch.object(singboxctl, "fuzzel_input", return_value="example.com"),
            mock.patch.object(singboxctl, "menu_apply") as apply,
            mock.patch.object(singboxctl, "notify"),
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        apply.assert_called_once_with()
        self.assertEqual(select.call_count, 3)

    def test_menu_apply_notifications(self) -> None:
        with (
            mock.patch.object(singboxctl, "config_is_applied", return_value=False),
            mock.patch.object(singboxctl, "read_rules", return_value=[]),
            mock.patch.object(
                singboxctl,
                "render_config",
                return_value={"route": {"rules": []}},
            ),
            mock.patch.object(singboxctl, "dump_config", return_value="{}\n"),
            mock.patch.object(singboxctl, "install_config"),
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            singboxctl.menu_apply()
        notify.assert_called_once_with("sing-box config applied", "0 rules")

    def test_menu_apply_already_applied(self) -> None:
        with (
            mock.patch.object(singboxctl, "config_is_applied", return_value=True),
            mock.patch.object(singboxctl, "install_config") as install,
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            singboxctl.menu_apply()
        install.assert_not_called()
        notify.assert_called_once_with("sing-box", "Already applied", "low", 3000)

    def test_menu_apply_failure_notification(self) -> None:
        with (
            mock.patch.object(singboxctl, "config_is_applied", return_value=False),
            mock.patch.object(singboxctl, "read_rules", side_effect=OSError("boom")),
            mock.patch.object(singboxctl, "notify") as notify,
        ):
            singboxctl.menu_apply()
        notify.assert_called_once_with(
            "sing-box apply failed", "boom", "critical", 6000
        )

    def test_restore_config_removes_new_file(self) -> None:
        destination = Path(self.tempdir.name) / "new-config.json"
        with (
            mock.patch.object(singboxctl, "privileged", side_effect=lambda cmd: cmd),
            mock.patch.object(singboxctl, "run_checked") as run_checked,
        ):
            singboxctl.restore_config(destination, None, existed_before=False)
        run_checked.assert_called_once_with(
            ["rm", "-f", str(destination)], capture_output=True
        )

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

    def test_menu_view_config_opens_terminal(self) -> None:
        with (
            mock.patch.object(
                singboxctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(singboxctl, "fuzzel_select", return_value="View config"),
            mock.patch.object(singboxctl, "open_terminal") as open_terminal,
        ):
            code, _ = self.run_main("menu")
        self.assertEqual(code, 0)
        title, command = open_terminal.call_args.args
        self.assertEqual(title, "sing-box config")
        self.assertEqual(command[:3], ["sh", "-c", command[2]])
        self.assertIn("| bat --language=json", command[2])
        self.assertIn("--paging=always", command[2])

    def test_menu_view_config_falls_back_to_less(self) -> None:
        with (
            mock.patch.object(singboxctl.shutil, "which", return_value=None),
            mock.patch.object(singboxctl, "open_terminal") as open_terminal,
        ):
            singboxctl.menu_view_config()
        self.assertIn("| less -R", open_terminal.call_args.args[1][2])


if __name__ == "__main__":
    unittest.main()
