# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the dnscrypt-proxy configuration CLI."""

import contextlib
import importlib.machinery
import importlib.util
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_local" / "bin" / "executable_dnscryptctl"
loader = importlib.machinery.SourceFileLoader("dnscryptctl", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
dnscryptctl = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = dnscryptctl
loader.exec_module(dnscryptctl)

BASE = """\
server_names = ['a']
listen_addresses = ['127.0.0.1:53']
# @include-private:routes@
"""
PRIVATE = """\
# @block:routes@
[anonymized_dns]
routes = []
# @end:routes@
"""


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


class RenderTests(unittest.TestCase):
    def test_render_inserts_blocks(self) -> None:
        rendered = dnscryptctl.render_config_text(BASE, PRIVATE)
        self.assertIn("[anonymized_dns]", rendered)
        self.assertNotIn("@include-private", rendered)

    def test_missing_block_rejected(self) -> None:
        with self.assertRaises(ValueError):
            dnscryptctl.render_config_text("# @include-private:missing@\n", PRIVATE)

    def test_unused_block_rejected(self) -> None:
        with self.assertRaises(ValueError):
            dnscryptctl.render_config_text("listen_addresses = []\n", PRIVATE)

    def test_unclosed_block_rejected(self) -> None:
        with self.assertRaises(ValueError):
            dnscryptctl.parse_private_blocks("# @block:x@\nfoo = 1\n")

    def test_invalid_toml_rejected(self) -> None:
        with self.assertRaises(ValueError):
            dnscryptctl.render_config_text("foo = [\n", "")


class CollectFilesTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.source = Path(self.tempdir.name)
        (self.source / "base.toml").write_text(BASE, encoding="utf-8")
        (self.source / "private.toml").write_text(PRIVATE, encoding="utf-8")
        (self.source / "allowed-names.txt").write_text(
            "example.com\n", encoding="utf-8"
        )
        (self.source / "domains-blocklist.conf").write_text(
            "https://example.org/list.txt\n", encoding="utf-8"
        )

    def test_collects_rendered_config_and_existing_files(self) -> None:
        files = dnscryptctl.collect_files(self.source)
        self.assertEqual(
            set(files),
            {"dnscrypt-proxy.toml", "allowed-names.txt", "domains-blocklist.conf"},
        )
        self.assertIn(b"listen_addresses", files["dnscrypt-proxy.toml"])

    def test_requires_allowed_names(self) -> None:
        (self.source / "allowed-names.txt").unlink()
        with self.assertRaises(ValueError):
            dnscryptctl.collect_files(self.source)

    def test_ignores_unmanaged_package_files(self) -> None:
        (self.source / "cloaking-rules.txt").write_text(
            "example.org 127.0.0.1\n", encoding="utf-8"
        )
        (self.source / "blocked-ips.txt").write_text("203.0.113.1\n", encoding="utf-8")
        files = dnscryptctl.collect_files(self.source)
        self.assertNotIn("cloaking-rules.txt", files)
        self.assertNotIn("blocked-ips.txt", files)


class ValidationTests(unittest.TestCase):
    def make_files(self) -> dict[str, bytes]:
        return {
            dnscryptctl.CONFIG_NAME: (
                b"allowed_names_file = '/etc/dnscrypt-proxy/allowed-names.txt'\n"
            ),
            "allowed-names.txt": b"example.com\n",
            "domains-blocklist.conf": b"https://example.org/list.txt\n",
        }

    def test_check_source_files_uses_staged_paths(self) -> None:
        files = self.make_files()
        with mock.patch.object(dnscryptctl, "check_config_text") as check:
            dnscryptctl.check_source_files(files)
        check.assert_called_once()
        text = check.call_args.args[0]
        self.assertNotIn("/etc/dnscrypt-proxy/allowed-names.txt", text)
        self.assertIn("allowed-names.txt", text)

    def test_missing_blocklist_file_rejected(self) -> None:
        files = self.make_files()
        files["domains-blocklist.conf"] = b"file:missing.txt\n"
        with self.assertRaises(ValueError):
            dnscryptctl.check_source_files(files)

    def test_invalid_regex_rejected(self) -> None:
        files = self.make_files()
        files["allowed-names.txt"] = b"regex: [\n"
        with self.assertRaises(ValueError):
            dnscryptctl.check_source_files(files)

    def test_invalid_blocklist_entry_rejected(self) -> None:
        files = self.make_files()
        files["domains-blocklist.conf"] = b"not-a-url\n"
        with self.assertRaises(ValueError):
            dnscryptctl.check_source_files(files)

    def test_invalid_utf8_rejected(self) -> None:
        files = self.make_files()
        files["allowed-names.txt"] = b"\xff\xfe\n"
        with self.assertRaises(ValueError):
            dnscryptctl.check_source_files(files)


class BlocklistTests(unittest.TestCase):
    def test_parse_sections_comments_and_file_entries(self) -> None:
        text = """\
###################
#   Advertising   #
###################

https://example.org/a.txt # comment
file:local.txt
# another comment

#############
#   Other   #
#############
https://example.org/b.txt
"""
        entries = dnscryptctl.parse_blocklist(text)
        self.assertEqual(
            entries,
            [
                dnscryptctl.LinkEntry(
                    5, "Advertising", "https://example.org/a.txt", "comment"
                ),
                dnscryptctl.LinkEntry(12, "Other", "https://example.org/b.txt", ""),
            ],
        )

    def test_collect_link_results_marks_duplicates_and_errors(self) -> None:
        entries = [
            dnscryptctl.LinkEntry(1, "A", "https://example.org/a", ""),
            dnscryptctl.LinkEntry(2, "A", "https://example.org/a", ""),
            dnscryptctl.LinkEntry(3, "B", "https://example.org/b", ""),
        ]
        with mock.patch.object(
            dnscryptctl,
            "check_url",
            side_effect=lambda url, _timeout: (
                ("200", "https://example.org/a", "")
                if url.endswith("/a")
                else ("ERR", "", "timeout")
            ),
        ):
            results = dnscryptctl.collect_link_results(entries)
        self.assertFalse(results[0].duplicate)
        self.assertTrue(results[1].duplicate)
        self.assertEqual(results[2].status, "ERR")
        self.assertEqual(results[2].error, "timeout")


class CheckUrlTests(unittest.TestCase):
    def test_range_416_falls_back_to_head(self) -> None:
        range_result = mock.Mock(
            returncode=0, stdout="416\thttps://example.org/a\n", stderr=""
        )
        head_result = mock.Mock(
            returncode=0, stdout="200\thttps://example.org/a\n", stderr=""
        )
        with mock.patch.object(
            dnscryptctl.subprocess, "run", side_effect=[range_result, head_result]
        ) as run:
            result = dnscryptctl.check_url("https://example.org/a")
        self.assertEqual(result, ("200", "https://example.org/a", ""))
        self.assertEqual(run.call_count, 2)
        self.assertIn("--head", run.call_args_list[1].args[0])

    def test_range_416_head_404(self) -> None:
        range_result = mock.Mock(
            returncode=0, stdout="416\thttps://example.org/a\n", stderr=""
        )
        head_result = mock.Mock(
            returncode=0, stdout="404\thttps://example.org/a\n", stderr=""
        )
        with mock.patch.object(
            dnscryptctl.subprocess, "run", side_effect=[range_result, head_result]
        ):
            result = dnscryptctl.check_url("https://example.org/a")
        self.assertEqual(result, ("404", "https://example.org/a", ""))

    def test_non_ok_status_colors(self) -> None:
        self.assertEqual(
            dnscryptctl.colorize_link_status("416", True),
            f"{dnscryptctl.ANSI_RED}416{dnscryptctl.ANSI_RESET}",
        )
        self.assertEqual(
            dnscryptctl.colorize_link_status("REDIRECT", True),
            f"{dnscryptctl.ANSI_YELLOW}REDIRECT{dnscryptctl.ANSI_RESET}",
        )


class CheckLinksTests(unittest.TestCase):
    class TtyStdout(io.StringIO):
        def isatty(self) -> bool:
            return True

    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        root = Path(self.tempdir.name)
        self.source = root / "source"
        self.cache = root / "cache"
        self.source.mkdir()
        self.blocklist = self.source / "domains-blocklist.conf"
        self.blocklist.write_text(
            "###################\n"
            "#   Advertising   #\n"
            "###################\n\n"
            "https://example.org/ok.txt # [A] ads\n"
            "https://example.org/bad.txt # [B] bad\n",
            encoding="utf-8",
        )
        self.env = mock.patch.dict(
            os.environ,
            {
                "DNSCRYPTCTL_SOURCE": str(self.source),
                "XDG_CACHE_HOME": str(self.cache),
            },
        )
        self.env.start()
        self.addCleanup(self.env.stop)
        self.now = 1_700_000_000.0
        self.time_patch = mock.patch.object(
            dnscryptctl.time, "time", side_effect=lambda: self.now
        )
        self.time_patch.start()
        self.addCleanup(self.time_patch.stop)
        self.checked_urls: list[str] = []

        def fake_check(url: str, _timeout: int) -> tuple[str, str, str]:
            self.checked_urls.append(url)
            if url.endswith("/bad.txt"):
                return "ERR", "", "timeout"
            return "200", url, ""

        self.check_patch = mock.patch.object(
            dnscryptctl, "check_url", side_effect=fake_check
        )
        self.check_patch.start()
        self.addCleanup(self.check_patch.stop)

    def run_check_links(self, *extra: str) -> str:
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            code = dnscryptctl.main(["check-links", "--color=never", *extra])
        self.assertEqual(code, 0)
        return stdout.getvalue()

    def test_check_links_no_links_message(self) -> None:
        self.blocklist.write_text("# empty\n", encoding="utf-8")
        output = self.run_check_links()
        self.assertEqual(output, f"No links found in {self.blocklist}.\n")

    def test_check_links_colorizes_ok_green_and_err_red(self) -> None:
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            code = dnscryptctl.main(["check-links", "--color=always"])
        self.assertEqual(code, 0)
        output = stdout.getvalue()
        plain = dnscryptctl.ANSI_ESCAPE_RE.sub("", output)
        self.assertIn("Links: 2\nDuplicates: 0\nNeeds attention: 1\n", plain)
        self.assertIn("[Advertising]\n5  OK   https://example.org/ok.txt", plain)
        self.assertIn("6  ERR  https://example.org/bad.txt timeout", plain)
        self.assertNotIn("All links:", plain)
        self.assertIn("─" * 20, plain)
        self.assertIn(
            f"Link report for {self.blocklist}\n" + "─" * 20,
            plain,
        )
        self.assertIn(f"{dnscryptctl.ANSI_GREEN}OK {dnscryptctl.ANSI_RESET}", output)
        self.assertIn(f"{dnscryptctl.ANSI_RED}ERR{dnscryptctl.ANSI_RESET}", output)

    def test_check_links_uses_cache_and_no_cache(self) -> None:
        first = self.run_check_links()
        self.assertIn("Cache: refreshed", first)
        self.assertEqual(len(self.checked_urls), 2)

        self.now += 60
        second = self.run_check_links()
        self.assertIn("Cache: hit (checked 1m ago)", second)
        self.assertEqual(len(self.checked_urls), 2)

        forced = self.run_check_links("--no-cache")
        self.assertIn("Cache: refreshed", forced)
        self.assertEqual(len(self.checked_urls), 4)

    def test_check_links_no_cache_errors_rechecks_only_problems(self) -> None:
        self.run_check_links()
        self.assertEqual(len(self.checked_urls), 2)
        output = self.run_check_links("--no-cache", "errors")
        self.assertIn("Cache: refreshed (1 rechecked)", output)
        self.assertEqual(len(self.checked_urls), 3)
        self.assertTrue(self.checked_urls[-1].endswith("/bad.txt"))
        output_all = self.run_check_links("--no-cache", "all")
        self.assertIn("Cache: refreshed", output_all)
        self.assertEqual(len(self.checked_urls), 5)

    def test_check_links_refreshes_after_ttl_or_source_change(self) -> None:
        self.run_check_links()
        self.now += dnscryptctl.LINK_CACHE_TTL + 1
        expired = self.run_check_links()
        self.assertIn("Cache: refreshed", expired)
        self.assertEqual(len(self.checked_urls), 4)

        with self.blocklist.open("a", encoding="utf-8") as stream:
            stream.write("https://example.org/new.txt # [C] new\n")
        changed = self.run_check_links()
        self.assertIn("Cache: refreshed", changed)
        self.assertEqual(len(self.checked_urls), 7)

    def test_check_links_ignores_corrupt_cache(self) -> None:
        cache_file = dnscryptctl.link_cache_path(self.blocklist)
        cache_file.parent.mkdir(parents=True, exist_ok=True)
        cache_file.write_text("{not json", encoding="utf-8")
        output = self.run_check_links()
        self.assertIn("Cache: refreshed", output)
        self.assertEqual(len(self.checked_urls), 2)

    def test_check_links_rechecks_only_stale_error_results(self) -> None:
        self.run_check_links()
        self.assertEqual(len(self.checked_urls), 2)
        self.now += dnscryptctl.LINK_ERROR_CACHE_TTL + 1
        output = self.run_check_links()
        self.assertIn("Cache: refreshed (1 rechecked)", output)
        self.assertEqual(len(self.checked_urls), 3)
        self.assertTrue(self.checked_urls[-1].endswith("/bad.txt"))
        self.now += 60
        cached = self.run_check_links()
        self.assertIn("Cache: hit", cached)
        self.assertEqual(len(self.checked_urls), 3)

    def test_link_report_should_page_counts_wrapped_lines(self) -> None:
        with mock.patch.object(
            dnscryptctl.shutil,
            "get_terminal_size",
            return_value=mock.Mock(columns=20, lines=3),
        ):
            self.assertFalse(dnscryptctl.link_report_should_page("x" * 20 + "\n"))
            self.assertTrue(dnscryptctl.link_report_should_page("x" * 41 + "\n"))
            self.assertFalse(
                dnscryptctl.link_report_should_page(
                    f"{dnscryptctl.ANSI_GREEN}OK{dnscryptctl.ANSI_RESET}\n"
                )
            )

    def test_check_links_pages_when_report_does_not_fit(self) -> None:
        tty = self.TtyStdout()
        result = mock.Mock(returncode=0)
        with (
            mock.patch.object(dnscryptctl.sys, "stdout", tty),
            mock.patch.object(
                dnscryptctl.shutil,
                "get_terminal_size",
                return_value=mock.Mock(lines=2, columns=80),
            ),
            mock.patch.object(
                dnscryptctl.shutil, "which", return_value="/usr/bin/less"
            ),
            mock.patch.object(
                dnscryptctl.subprocess, "run", return_value=result
            ) as run,
        ):
            code = dnscryptctl.main(["check-links", "--color=never"])
        self.assertEqual(code, 0)
        run.assert_called_once()
        self.assertEqual(run.call_args.args[0], ["/usr/bin/less", "-R", "-+F"])
        self.assertIn("Link report", run.call_args.kwargs["input"])
        self.assertEqual(tty.getvalue(), "")

    def test_check_links_no_pager_and_fitting_report_print_directly(self) -> None:
        for extra, height in ((["--no-pager"], 2), ([], 100)):
            with self.subTest(extra=extra, height=height):
                tty = self.TtyStdout()
                with (
                    mock.patch.object(dnscryptctl.sys, "stdout", tty),
                    mock.patch.object(
                        dnscryptctl.shutil,
                        "get_terminal_size",
                        return_value=mock.Mock(lines=height, columns=80),
                    ),
                    mock.patch.object(
                        dnscryptctl.shutil, "which", return_value="/usr/bin/less"
                    ),
                    mock.patch.object(dnscryptctl.subprocess, "run") as run,
                ):
                    code = dnscryptctl.main(["check-links", "--color=never", *extra])
                self.assertEqual(code, 0)
                run.assert_not_called()
                self.assertIn("Link report", tty.getvalue())
                self.checked_urls.clear()


class DiffTests(unittest.TestCase):
    def test_diff_command_modes(self) -> None:
        command, env = dnscryptctl.diff_command(no_pager=False, pager=None, is_tty=True)
        self.assertEqual(command[1], "--paginate")
        self.assertIsNone(env)

        command, env = dnscryptctl.diff_command(
            no_pager=False, pager=None, is_tty=False
        )
        self.assertEqual(command[1], "--no-pager")
        self.assertIsNone(env)

        command, env = dnscryptctl.diff_command(no_pager=True, pager=None, is_tty=True)
        self.assertEqual(command[1], "--no-pager")
        self.assertIsNone(env)

        command, env = dnscryptctl.diff_command(
            no_pager=False, pager="cat", is_tty=False
        )
        self.assertEqual(command[1], "--paginate")
        self.assertEqual(env, {"GIT_PAGER": "cat"})

    def test_no_changes_does_not_run_git(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            destination = Path(directory)
            (destination / "config.toml").write_text("same\n", encoding="utf-8")
            stdout = io.StringIO()
            with (
                mock.patch.object(dnscryptctl.subprocess, "run") as run,
                contextlib.redirect_stdout(stdout),
            ):
                code = dnscryptctl.show_diff({"config.toml": b"same\n"}, destination)
        self.assertEqual(code, 0)
        self.assertEqual(stdout.getvalue(), "No changes.\n")
        run.assert_not_called()

    def test_show_diff_runs_git_with_pager(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            destination = Path(directory)
            (destination / "config.toml").write_text("old\n", encoding="utf-8")
            result = mock.Mock(returncode=1)
            with mock.patch.object(
                dnscryptctl.subprocess, "run", return_value=result
            ) as run:
                code = dnscryptctl.show_diff(
                    {"config.toml": b"new\n"}, destination, pager="cat"
                )
        self.assertEqual(code, 0)
        run.assert_called_once()
        args, kwargs = run.call_args
        self.assertEqual(args[0][1], "--paginate")
        self.assertEqual(
            args[0][2:], ["diff", "--no-index", "--", "current", "generated"]
        )
        self.assertEqual(kwargs["env"]["GIT_PAGER"], "cat")

    def test_show_diff_multiple_files(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            destination = Path(directory)
            (destination / "config.toml").write_text("old\n", encoding="utf-8")
            (destination / "allowed.txt").write_text("same\n", encoding="utf-8")
            result = mock.Mock(returncode=1)
            seen: dict[str, bytes] = {}

            def fake_run(command, cwd, env, check):
                root = Path(cwd)
                for path in sorted(root.rglob("*")):
                    if path.is_file():
                        seen[str(path.relative_to(root))] = path.read_bytes()
                return result

            with mock.patch.object(dnscryptctl.subprocess, "run", side_effect=fake_run):
                code = dnscryptctl.show_diff(
                    {
                        "config.toml": b"new\n",
                        "allowed.txt": b"same\n",
                    },
                    destination,
                    no_pager=True,
                )
        self.assertEqual(code, 0)
        self.assertEqual(
            seen,
            {
                "current/config.toml": b"old\n",
                "generated/config.toml": b"new\n",
            },
        )

    def test_show_diff_failure_is_reported(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            destination = Path(directory)
            result = mock.Mock(returncode=128)
            with (
                mock.patch.object(dnscryptctl.subprocess, "run", return_value=result),
                self.assertRaises(ValueError),
            ):
                dnscryptctl.show_diff(
                    {"config.toml": b"new\n"}, destination, no_pager=True
                )

    def test_show_diff_ignores_pipe_close(self) -> None:
        for returncode in (-13, 141):
            with (
                self.subTest(returncode=returncode),
                tempfile.TemporaryDirectory() as directory,
            ):
                destination = Path(directory)
                result = mock.Mock(returncode=returncode)
                with mock.patch.object(
                    dnscryptctl.subprocess, "run", return_value=result
                ):
                    self.assertEqual(
                        dnscryptctl.show_diff(
                            {"config.toml": b"new\n"},
                            destination,
                            no_pager=True,
                        ),
                        0,
                    )


class ApplyTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        root = Path(self.tempdir.name)
        self.source = root / "source"
        self.destination = root / "dest"
        self.source.mkdir()
        self.destination.mkdir()
        (self.source / "base.toml").write_text(BASE, encoding="utf-8")
        (self.source / "private.toml").write_text(PRIVATE, encoding="utf-8")
        (self.source / "allowed-names.txt").write_text(
            "example.com\n", encoding="utf-8"
        )
        self.env = mock.patch.dict(
            os.environ,
            {
                "DNSCRYPTCTL_SOURCE": str(self.source),
                "DNSCRYPTCTL_DEST": str(self.destination),
            },
        )
        self.env.start()
        self.addCleanup(self.env.stop)

    def test_apply_skips_install_when_unchanged(self) -> None:
        files = dnscryptctl.collect_files(self.source)
        for name, content in files.items():
            (self.destination / name).write_bytes(content)
        stdout = io.StringIO()
        with (
            mock.patch.object(dnscryptctl, "service_is_active", return_value=True),
            mock.patch.object(dnscryptctl, "check_config_text"),
            mock.patch.object(dnscryptctl, "install_files") as install,
            contextlib.redirect_stdout(stdout),
        ):
            code = dnscryptctl.main(["apply"])
        self.assertEqual(code, 0)
        install.assert_not_called()
        self.assertEqual(
            stdout.getvalue(), f"Already up to date: {self.destination}.\n"
        )

    def test_apply_starts_inactive_service_when_unchanged(self) -> None:
        files = dnscryptctl.collect_files(self.source)
        for name, content in files.items():
            (self.destination / name).write_bytes(content)
        stdout = io.StringIO()
        with (
            mock.patch.object(dnscryptctl, "service_is_active", return_value=False),
            mock.patch.object(dnscryptctl, "apply_service") as apply_service,
            mock.patch.object(dnscryptctl, "install_files") as install,
            contextlib.redirect_stdout(stdout),
        ):
            code = dnscryptctl.main(["apply"])
        self.assertEqual(code, 0)
        apply_service.assert_called_once_with(was_active=False)
        install.assert_not_called()
        self.assertEqual(stdout.getvalue(), "Started dnscrypt-proxy.\n")

    def test_apply_no_restart_does_not_start_inactive_service(self) -> None:
        files = dnscryptctl.collect_files(self.source)
        for name, content in files.items():
            (self.destination / name).write_bytes(content)
        with (
            mock.patch.object(dnscryptctl, "service_is_active", return_value=False),
            mock.patch.object(dnscryptctl, "apply_service") as apply_service,
            contextlib.redirect_stdout(io.StringIO()),
        ):
            code = dnscryptctl.main(["apply", "--no-restart"])
        self.assertEqual(code, 0)
        apply_service.assert_not_called()

    def test_apply_installs_and_passes_no_restart(self) -> None:
        stdout = io.StringIO()
        with (
            mock.patch.object(dnscryptctl, "check_config_text"),
            mock.patch.object(dnscryptctl, "install_files") as install,
            contextlib.redirect_stdout(stdout),
        ):
            code = dnscryptctl.main(["apply", "--no-restart"])
        self.assertEqual(code, 0)
        install.assert_called_once()
        self.assertFalse(install.call_args.kwargs["reload_service"])
        self.assertEqual(
            stdout.getvalue(),
            f"Installed {self.destination / dnscryptctl.CONFIG_NAME}.\n",
        )

    def test_check_prints_configuration_status(self) -> None:
        stdout = io.StringIO()
        with (
            mock.patch.object(dnscryptctl, "check_source_files"),
            contextlib.redirect_stdout(stdout),
        ):
            code = dnscryptctl.main(["check"])
        self.assertEqual(code, 0)
        self.assertEqual(stdout.getvalue(), "Configuration OK.\n")

    def test_apply_service_reloads_active_service(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(dnscryptctl, "run_checked", return_value=result) as run,
            mock.patch.object(dnscryptctl, "wait_for_active", return_value=True),
        ):
            dnscryptctl.apply_service(was_active=True)
        run.assert_called_once_with(
            ["systemctl", "reload", "dnscrypt-proxy"], capture_output=True
        )

    def test_apply_service_starts_inactive_service(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(dnscryptctl, "run_checked", return_value=result) as run,
            mock.patch.object(dnscryptctl, "wait_for_active", return_value=True),
        ):
            dnscryptctl.apply_service(was_active=False)
        run.assert_called_once_with(
            ["systemctl", "start", "dnscrypt-proxy"], capture_output=True
        )

    def test_apply_service_reload_failure(self) -> None:
        result = mock.Mock(returncode=1, stdout="", stderr="no ExecReload")
        with (
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(dnscryptctl, "run_checked", return_value=result),
            mock.patch.object(dnscryptctl, "wait_for_active"),
            self.assertRaises(ValueError),
        ):
            dnscryptctl.apply_service(was_active=True)

    def test_install_files_writes_staged_files(self) -> None:
        with (
            mock.patch.object(dnscryptctl, "service_is_active", return_value=True),
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(
                dnscryptctl, "run_checked", side_effect=fake_install_command
            ),
            mock.patch.object(dnscryptctl, "apply_service") as apply_service,
        ):
            dnscryptctl.install_files(
                {
                    dnscryptctl.CONFIG_NAME: b"new config\n",
                    "allowed-names.txt": b"example.org\n",
                },
                self.destination,
            )
        self.assertEqual(
            (self.destination / dnscryptctl.CONFIG_NAME).read_bytes(), b"new config\n"
        )
        self.assertEqual(
            (self.destination / "allowed-names.txt").read_bytes(), b"example.org\n"
        )
        apply_service.assert_called_once_with(True)

    def test_install_files_restores_destination_on_reload_failure(self) -> None:
        (self.destination / dnscryptctl.CONFIG_NAME).write_bytes(b"old config\n")
        with (
            mock.patch.object(dnscryptctl, "service_is_active", return_value=True),
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(
                dnscryptctl, "run_checked", side_effect=fake_install_command
            ),
            mock.patch.object(
                dnscryptctl,
                "apply_service",
                side_effect=ValueError("reload failed"),
            ),
            self.assertRaisesRegex(ValueError, "reload failed"),
        ):
            dnscryptctl.install_files(
                {
                    dnscryptctl.CONFIG_NAME: b"new config\n",
                    "allowed-names.txt": b"example.org\n",
                },
                self.destination,
            )
        self.assertEqual(
            (self.destination / dnscryptctl.CONFIG_NAME).read_bytes(), b"old config\n"
        )
        self.assertFalse((self.destination / "allowed-names.txt").exists())

    def test_restore_files_restores_previous_files(self) -> None:
        (self.destination / dnscryptctl.CONFIG_NAME).write_bytes(b"new config\n")
        (self.destination / "allowed-names.txt").write_bytes(b"new allowed\n")
        with (
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(
                dnscryptctl, "run_checked", side_effect=fake_install_command
            ),
        ):
            dnscryptctl.restore_files(
                self.destination,
                {
                    dnscryptctl.CONFIG_NAME: b"old config\n",
                    "allowed-names.txt": None,
                },
            )
        self.assertEqual(
            (self.destination / dnscryptctl.CONFIG_NAME).read_bytes(), b"old config\n"
        )
        self.assertFalse((self.destination / "allowed-names.txt").exists())

    def test_install_files_rolls_back_on_service_failure(self) -> None:
        result = mock.Mock(returncode=0, stdout="", stderr="")
        with (
            mock.patch.object(dnscryptctl, "service_is_active", return_value=True),
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(dnscryptctl, "run_checked", return_value=result),
            mock.patch.object(
                dnscryptctl,
                "apply_service",
                side_effect=ValueError("reload failed"),
            ),
            mock.patch.object(dnscryptctl, "restore_files") as restore,
            mock.patch.object(dnscryptctl, "restore_service") as restore_service,
            self.assertRaises(ValueError),
        ):
            dnscryptctl.install_files(
                {"dnscrypt-proxy.toml": b"new\n"}, self.destination
            )
        restore.assert_called_once()
        restore_service.assert_called_once_with(True)

    def test_restore_files_reports_failure(self) -> None:
        result = mock.Mock(returncode=1, stdout="", stderr="permission denied")
        with (
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(dnscryptctl, "run_checked", return_value=result),
            self.assertRaisesRegex(ValueError, "cannot restore files"),
        ):
            dnscryptctl.restore_files(
                self.destination, {"dnscrypt-proxy.toml": b"old\n"}
            )

    def test_restore_service_reports_fallback_failure(self) -> None:
        result = mock.Mock(returncode=1, stdout="", stderr="restart failed")
        with (
            mock.patch.object(dnscryptctl, "privileged", side_effect=lambda c: c),
            mock.patch.object(dnscryptctl, "run_checked", return_value=result) as run,
            self.assertRaisesRegex(ValueError, "cannot restore dnscrypt-proxy"),
        ):
            dnscryptctl.restore_service(was_active=True)
        self.assertEqual(run.call_count, 2)

    def test_apply_pager_flags_are_mutually_exclusive(self) -> None:
        parser = dnscryptctl.build_parser()
        self.assertEqual(parser.parse_args(["diff", "--pager=cat"]).pager, "cat")
        self.assertTrue(parser.parse_args(["diff", "--no-pager"]).no_pager)
        self.assertEqual(parser.parse_args(["render", "--pager=bat"]).pager, "bat")
        self.assertTrue(parser.parse_args(["render", "--no-pager"]).no_pager)
        self.assertEqual(
            parser.parse_args(["check-links", "--pager=less"]).pager, "less"
        )
        self.assertEqual(
            parser.parse_args(["check-links", "--no-cache"]).no_cache,
            "all",
        )
        self.assertEqual(
            parser.parse_args(["check-links", "--no-cache", "all"]).no_cache,
            "all",
        )
        self.assertEqual(
            parser.parse_args(["check-links", "--no-cache", "errors"]).no_cache,
            "errors",
        )
        with self.assertRaises(SystemExit):
            parser.parse_args(["diff", "--no-pager", "--pager=cat"])
        with self.assertRaises(SystemExit):
            parser.parse_args(["apply", "--dry-run", "--no-pager", "--pager=cat"])
        with self.assertRaises(SystemExit):
            parser.parse_args(["render", "--no-pager", "--pager=cat"])
        with self.assertRaises(SystemExit):
            parser.parse_args(["check-links", "--no-pager", "--pager=cat"])

    def test_help_descriptions_start_with_capital(self) -> None:
        for argv in (["--help"], ["render", "--help"], ["check-links", "--help"]):
            stdout = io.StringIO()
            with (
                self.subTest(argv=argv),
                contextlib.redirect_stdout(stdout),
                self.assertRaises(SystemExit),
            ):
                dnscryptctl.main(argv)
            text = stdout.getvalue()
            self.assertIn("Show this help message and exit", text)
            self.assertNotIn("show this help message and exit", text)

    def test_privileged_uses_askpass_without_tty(self) -> None:
        with (
            mock.patch.object(dnscryptctl.os, "geteuid", return_value=1000),
            mock.patch.object(dnscryptctl, "stdin_is_tty", return_value=False),
            mock.patch.object(dnscryptctl, "askpass_available", return_value=True),
        ):
            self.assertEqual(
                dnscryptctl.privileged(["install", "a", "b"]),
                ["sudo", "-A", "install", "a", "b"],
            )


class MenuTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.source = Path(self.tempdir.name)
        self.env = mock.patch.dict(os.environ, {"DNSCRYPTCTL_SOURCE": str(self.source)})
        self.env.start()
        self.addCleanup(self.env.stop)

    def test_normalize_pattern_entry(self) -> None:
        self.assertEqual(
            dnscryptctl.normalize_pattern_entry("Example.COM"), "example.com"
        )
        self.assertEqual(
            dnscryptctl.normalize_pattern_entry("https://example.org/path"),
            "example.org",
        )
        self.assertEqual(
            dnscryptctl.normalize_pattern_entry("regex: ^ads[0-9]+\\.example\\.com$"),
            "regex: ^ads[0-9]+\\.example\\.com$",
        )
        with self.assertRaises(ValueError):
            dnscryptctl.normalize_pattern_entry("regex: [")
        with self.assertRaises(ValueError):
            dnscryptctl.normalize_pattern_entry("  ")

    def test_menu_show_diff_notifies_when_unchanged(self) -> None:
        (self.source / "base.toml").write_text(BASE, encoding="utf-8")
        (self.source / "private.toml").write_text(PRIVATE, encoding="utf-8")
        (self.source / "allowed-names.txt").write_text(
            "example.com\n", encoding="utf-8"
        )
        destination = Path(self.tempdir.name) / "dest"
        destination.mkdir()
        for name, content in dnscryptctl.collect_files().items():
            (destination / name).write_bytes(content)
        with (
            mock.patch.object(dnscryptctl, "destination_dir", return_value=destination),
            mock.patch.object(dnscryptctl, "open_terminal") as open_terminal,
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            dnscryptctl.menu_show_diff()
        open_terminal.assert_not_called()
        notify.assert_called_once_with("dnscrypt-proxy", "No changes", "low", 3000)

    def test_menu_show_diff_notifies_invalid_config(self) -> None:
        with (
            mock.patch.object(dnscryptctl, "open_terminal") as open_terminal,
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            dnscryptctl.menu_show_diff()
        open_terminal.assert_not_called()
        notify.assert_called_once()
        self.assertEqual(notify.call_args.args[0], "dnscrypt-proxy diff failed")

    def test_menu_show_diff_opens_terminal_when_changed(self) -> None:
        (self.source / "base.toml").write_text(BASE, encoding="utf-8")
        (self.source / "private.toml").write_text(PRIVATE, encoding="utf-8")
        (self.source / "allowed-names.txt").write_text(
            "example.com\n", encoding="utf-8"
        )
        destination = Path(self.tempdir.name) / "dest"
        destination.mkdir()
        with (
            mock.patch.object(dnscryptctl, "destination_dir", return_value=destination),
            mock.patch.object(dnscryptctl, "open_terminal") as open_terminal,
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            dnscryptctl.menu_show_diff()
        open_terminal.assert_called_once_with(
            "dnscryptctl diff",
            [
                "env",
                "DELTA_PAGER=less -R -+F",
                str(Path(dnscryptctl.__file__).resolve()),
                "diff",
            ],
        )
        notify.assert_not_called()

    def test_menu_check_links_uses_pager(self) -> None:
        with mock.patch.object(dnscryptctl, "open_terminal") as open_terminal:
            dnscryptctl.menu_check_links()
        open_terminal.assert_called_once()
        title, command = open_terminal.call_args.args
        self.assertEqual(title, "dnscryptctl links")
        self.assertEqual(
            command[:3],
            ["sh", "-c", '"$1" check-links --color=always | less -R -+F'],
        )
        self.assertEqual(command[-1], str(Path(dnscryptctl.__file__).resolve()))

    def test_menu_view_config_does_not_wrap_long_lines(self) -> None:
        with (
            mock.patch.object(dnscryptctl.shutil, "which", return_value="/usr/bin/bat"),
            mock.patch.object(dnscryptctl, "open_terminal") as open_terminal,
        ):
            dnscryptctl.menu_view_config()
        open_terminal.assert_called_once()
        title, command = open_terminal.call_args.args
        self.assertEqual(title, "dnscryptctl config")
        self.assertIn("--wrap=never", command[2])
        self.assertIn('--pager "less -RS -+F"', command[2])

    def test_menu_returns_after_check_links_and_view_config(self) -> None:
        for action, handler in (
            ("Check links", "menu_check_links"),
            ("View config", "menu_view_config"),
        ):
            with (
                self.subTest(action=action),
                mock.patch.object(
                    dnscryptctl.shutil, "which", return_value="/usr/bin/fuzzel"
                ),
                mock.patch.object(
                    dnscryptctl,
                    "fuzzel_select",
                    side_effect=[action, dnscryptctl.MenuClosed()],
                ) as select,
                mock.patch.object(dnscryptctl, handler) as handler_mock,
            ):
                self.assertEqual(dnscryptctl.main(["menu"]), 0)
            handler_mock.assert_called_once()
            self.assertEqual(select.call_count, 2)

    def test_menu_lists_check_links_after_diff(self) -> None:
        items: list[str] = []

        def select(options: list[str], **_kwargs: object) -> str:
            items.extend(options)
            raise dnscryptctl.MenuClosed

        with (
            mock.patch.object(
                dnscryptctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(dnscryptctl, "fuzzel_select", side_effect=select),
        ):
            self.assertEqual(dnscryptctl.main(["menu"]), 0)
        self.assertEqual(
            items.index("Check links"),
            items.index("Show diff") + 1,
        )
        self.assertIn("Edit allowlist", items)
        self.assertIn("Edit local block", items)
        self.assertIn("Edit blocklist sources", items)
        self.assertNotIn("Add allowlist entry", items)
        self.assertNotIn("Remove allowlist entry", items)
        self.assertNotIn("Toggle allowlist subdomains", items)
        self.assertNotIn("Add blocklist source", items)
        self.assertNotIn("Remove blocklist source", items)

    def test_pattern_scope_options(self) -> None:
        self.assertEqual(
            dnscryptctl.pattern_scope_options("example.com"),
            [
                ("Only domain: =example.com", "=example.com"),
                ("Subdomains only: *.example.com", "*.example.com"),
            ],
        )
        self.assertEqual(
            dnscryptctl.pattern_scope_options("=example.com"),
            [
                ("Domain and subdomains: example.com", "example.com"),
                ("Subdomains only: *.example.com", "*.example.com"),
            ],
        )
        self.assertEqual(
            dnscryptctl.pattern_scope_options("*.example.com"),
            [
                ("Only domain: =example.com", "=example.com"),
                ("Domain and subdomains: example.com", "example.com"),
            ],
        )
        for value in (
            "regex: ^ads[0-9]+\\.example\\.com$",
            "ads*.example.*",
            "*sex*",
            "=*.example.com",
        ):
            with self.subTest(value=value), self.assertRaises(ValueError):
                dnscryptctl.pattern_scope_options(value)

    def test_replace_pattern_entry(self) -> None:
        path = self.source / "allowed-names.txt"
        path.write_text("example.com\nother.org\n", encoding="utf-8")
        self.assertEqual(
            dnscryptctl.replace_pattern_entry(
                "allowed-names.txt", "example.com", "=example.com"
            ),
            "=example.com",
        )
        self.assertEqual(
            dnscryptctl.pattern_entries(path.read_text(encoding="utf-8")),
            ["=example.com", "other.org"],
        )
        dnscryptctl.replace_pattern_entry(
            "allowed-names.txt", "=example.com", "*.example.com"
        )
        dnscryptctl.replace_pattern_entry(
            "allowed-names.txt", "*.example.com", "=example.com"
        )
        self.assertEqual(
            dnscryptctl.pattern_entries(path.read_text(encoding="utf-8")),
            ["=example.com", "other.org"],
        )
        path.write_text("*.example.com\n", encoding="utf-8")
        self.assertEqual(
            dnscryptctl.replace_pattern_entry(
                "allowed-names.txt", "*.example.com", "=example.com"
            ),
            "=example.com",
        )
        self.assertEqual(
            dnscryptctl.replace_pattern_entry(
                "allowed-names.txt", "=example.com", "*.example.com"
            ),
            "*.example.com",
        )
        path.write_text("example.com\n=example.com\n", encoding="utf-8")
        with self.assertRaises(ValueError):
            dnscryptctl.replace_pattern_entry(
                "allowed-names.txt", "example.com", "=example.com"
            )
        self.assertEqual(
            path.read_text(encoding="utf-8"), "example.com\n=example.com\n"
        )

    def test_menu_change_pattern_scope_flow(self) -> None:
        (self.source / "allowed-names.txt").write_text(
            "=example.com\n", encoding="utf-8"
        )
        with (
            mock.patch.object(
                dnscryptctl,
                "fuzzel_select",
                side_effect=[
                    "=example.com",
                    "Subdomains only: *.example.com",
                ],
            ) as select,
            mock.patch.object(
                dnscryptctl, "offer_apply", return_value="back"
            ) as offer_apply,
        ):
            self.assertEqual(
                dnscryptctl.menu_change_pattern_scope(
                    "allowed-names.txt", prompt="p", placeholder="x"
                ),
                "back",
            )
        self.assertEqual(select.call_args_list[0].args[0], ["=example.com"])
        self.assertEqual(select.call_args_list[0].kwargs["placeholder"], "x")
        self.assertEqual(
            select.call_args_list[1].args[0],
            [
                "Domain and subdomains: example.com",
                "Subdomains only: *.example.com",
            ],
        )
        self.assertEqual(
            select.call_args_list[1].kwargs["placeholder"], "Select new scope"
        )
        offer_apply.assert_called_once()
        self.assertEqual(
            dnscryptctl.pattern_entries(
                (self.source / "allowed-names.txt").read_text(encoding="utf-8")
            ),
            ["*.example.com"],
        )

    def test_menu_change_pattern_scope_rejects_regex(self) -> None:
        (self.source / "allowed-names.txt").write_text(
            "regex: ^ads[0-9]+\\.example\\.com$\n", encoding="utf-8"
        )
        entry = dnscryptctl.pattern_entries(
            (self.source / "allowed-names.txt").read_text(encoding="utf-8")
        )[0]
        with (
            mock.patch.object(dnscryptctl, "fuzzel_select", return_value=entry),
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            self.assertEqual(
                dnscryptctl.menu_change_pattern_scope(
                    "allowed-names.txt", prompt="p", placeholder="x"
                ),
                "back",
            )
        notify.assert_called_once_with(
            "dnscrypt-proxy edit failed",
            "Cannot change scope for regex entries",
            "critical",
            6000,
        )

    def test_add_and_remove_pattern_entry(self) -> None:
        (self.source / "allowed-names.txt").write_text(
            "example.com\nother.org\n", encoding="utf-8"
        )
        self.assertFalse(
            dnscryptctl.add_pattern_entry("allowed-names.txt", "example.com")
        )
        self.assertTrue(
            dnscryptctl.add_pattern_entry("allowed-names.txt", "new.example")
        )
        self.assertEqual(
            dnscryptctl.pattern_entries(
                (self.source / "allowed-names.txt").read_text(encoding="utf-8")
            ),
            ["example.com", "other.org", "new.example"],
        )
        self.assertTrue(
            dnscryptctl.remove_pattern_entry("allowed-names.txt", "other.org")
        )
        self.assertFalse(
            dnscryptctl.remove_pattern_entry("allowed-names.txt", "missing.org")
        )

    def test_update_blocklist_source_add_and_remove(self) -> None:
        text = (
            "# header\n\n"
            "###################\n"
            "#   Advertising   #\n"
            "###################\n\n"
            "https://example.org/a.txt # [A] ads\n\n"
            "################\n"
            "#   Other   #\n"
            "################\n\n"
            "https://example.org/b.txt # [B] other\n"
        )
        updated = dnscryptctl.update_blocklist_source(
            text,
            "Advertising",
            add=("https://example.org/aa.txt", "[AA] ads"),
        )
        entries = dnscryptctl.parse_blocklist(updated)
        self.assertEqual(
            [entry.url for entry in entries if entry.section == "Advertising"],
            ["https://example.org/a.txt", "https://example.org/aa.txt"],
        )
        removed = dnscryptctl.update_blocklist_source(
            updated,
            "Advertising",
            remove_url="https://example.org/a.txt",
        )
        self.assertEqual(
            [
                entry.url
                for entry in dnscryptctl.parse_blocklist(removed)
                if entry.section == "Advertising"
            ],
            ["https://example.org/aa.txt"],
        )

    def test_menu_closed_returns_zero(self) -> None:
        with (
            mock.patch.object(
                dnscryptctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                dnscryptctl, "fuzzel_select", side_effect=dnscryptctl.MenuClosed
            ),
        ):
            self.assertEqual(dnscryptctl.main(["menu"]), 0)

    def test_menu_add_allowlist_flow(self) -> None:
        (self.source / "allowed-names.txt").write_text(
            "example.com\n", encoding="utf-8"
        )
        with (
            mock.patch.object(
                dnscryptctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                dnscryptctl,
                "fuzzel_select",
                side_effect=[
                    "Edit allowlist",
                    "Add entry",
                    dnscryptctl.MenuClosed(),
                    dnscryptctl.MenuClosed(),
                ],
            ) as select,
            mock.patch.object(
                dnscryptctl, "fuzzel_input", return_value="new.example.org"
            ),
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            self.assertEqual(dnscryptctl.main(["menu"]), 0)
        self.assertEqual(
            select.call_args_list[1].args[0],
            ["Add entry", "Delete entry", "Change scope"],
        )
        self.assertEqual(select.call_args_list[2].args[0], ["Apply now", "Back"])
        self.assertIn(
            "new.example.org",
            dnscryptctl.pattern_entries(
                (self.source / "allowed-names.txt").read_text(encoding="utf-8")
            ),
        )
        notify.assert_called()

    def test_fuzzel_select_uses_only_match(self) -> None:
        result = mock.Mock(returncode=0, stdout="Example\n")
        with mock.patch.object(
            dnscryptctl.subprocess, "run", return_value=result
        ) as run:
            self.assertEqual(
                dnscryptctl.fuzzel_select(["Example"], prompt="p"), "Example"
            )
        command = run.call_args.args[0]
        self.assertIn("--only-match", command)
        self.assertEqual(run.call_args.kwargs["input"], "Example\n")

    def test_menu_apply_failure_returns_to_menu(self) -> None:
        with (
            mock.patch.object(
                dnscryptctl.shutil, "which", return_value="/usr/bin/fuzzel"
            ),
            mock.patch.object(
                dnscryptctl,
                "fuzzel_select",
                side_effect=["Apply changes", dnscryptctl.MenuClosed()],
            ) as select,
            mock.patch.object(dnscryptctl, "menu_apply", return_value=False),
        ):
            self.assertEqual(dnscryptctl.main(["menu"]), 0)
        self.assertEqual(select.call_count, 2)

    def test_menu_edit_pattern_submenu_dispatches(self) -> None:
        for action, handler in (
            ("Add entry", "menu_add_pattern"),
            ("Delete entry", "menu_remove_pattern"),
            ("Change scope", "menu_change_pattern_scope"),
        ):
            with (
                self.subTest(action=action),
                mock.patch.object(
                    dnscryptctl, "fuzzel_select", return_value=action
                ) as select,
                mock.patch.object(
                    dnscryptctl, handler, return_value="back"
                ) as handler_mock,
            ):
                self.assertEqual(
                    dnscryptctl.menu_edit_pattern(
                        "allowed-names.txt", prompt="p", add_placeholder="a"
                    ),
                    "back",
                )
            self.assertEqual(
                select.call_args.args[0],
                ["Add entry", "Delete entry", "Change scope"],
            )
            handler_mock.assert_called_once()

    def test_menu_edit_blocklist_sources_submenu(self) -> None:
        for action, handler in (
            ("Add source", "menu_add_blocklist_source"),
            ("Delete source", "menu_remove_blocklist_source"),
        ):
            with (
                self.subTest(action=action),
                mock.patch.object(
                    dnscryptctl, "fuzzel_select", return_value=action
                ) as select,
                mock.patch.object(
                    dnscryptctl, handler, return_value="back"
                ) as handler_mock,
            ):
                self.assertEqual(dnscryptctl.menu_edit_blocklist_sources(), "back")
            self.assertEqual(select.call_args.args[0], ["Add source", "Delete source"])
            handler_mock.assert_called_once()

    def test_offer_apply_escape_returns_back(self) -> None:
        with (
            mock.patch.object(
                dnscryptctl, "fuzzel_select", side_effect=dnscryptctl.MenuClosed
            ) as select,
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            self.assertEqual(dnscryptctl.offer_apply(), "back")
        self.assertEqual(select.call_args.args[0], ["Apply now", "Back"])
        self.assertEqual(select.call_args.kwargs["prompt"], "dnscrypt-proxy ")
        notify.assert_called_once_with(
            "dnscrypt-proxy", "Files changed, config not applied", "low", 3000
        )

    def test_offer_apply_back_returns_back(self) -> None:
        with (
            mock.patch.object(dnscryptctl, "fuzzel_select", return_value="Back"),
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            self.assertEqual(dnscryptctl.offer_apply(), "back")
        notify.assert_called_once_with(
            "dnscrypt-proxy", "Files changed, config not applied", "low", 3000
        )

    def test_offer_apply_failure_returns_back(self) -> None:
        with (
            mock.patch.object(dnscryptctl, "fuzzel_select", return_value="Apply now"),
            mock.patch.object(dnscryptctl, "menu_apply", return_value=False),
        ):
            self.assertEqual(dnscryptctl.offer_apply(), "back")

    def test_offer_apply_success_exits(self) -> None:
        with (
            mock.patch.object(dnscryptctl, "fuzzel_select", return_value="Apply now"),
            mock.patch.object(dnscryptctl, "menu_apply", return_value=True),
        ):
            self.assertEqual(dnscryptctl.offer_apply(), "exit")

    def test_notify_uses_dnscrypt_proxy_identity(self) -> None:
        result = mock.Mock(returncode=0)
        with (
            mock.patch.object(
                dnscryptctl.shutil, "which", return_value="/usr/bin/notify-send"
            ),
            mock.patch.object(
                dnscryptctl.subprocess, "run", return_value=result
            ) as run,
        ):
            dnscryptctl.notify("dnscrypt-proxy", "Installed file")
        command = run.call_args.args[0]
        self.assertEqual(command[command.index("-a") + 1], "dnscrypt-proxy")
        self.assertIn("string:x-dunst-stack-tag:dnscrypt-proxy", command)
        self.assertEqual(command[-2:], ["dnscrypt-proxy", "Installed file"])

    def test_menu_apply_capitalizes_notification_body(self) -> None:
        with (
            mock.patch.object(
                dnscryptctl,
                "apply_changes",
                return_value="installed /etc/dnscrypt-proxy/dnscrypt-proxy.toml",
            ),
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            self.assertTrue(dnscryptctl.menu_apply())
        notify.assert_called_once_with(
            "dnscrypt-proxy", "Installed /etc/dnscrypt-proxy/dnscrypt-proxy.toml"
        )

    def test_menu_apply_capitalizes_error_body(self) -> None:
        with (
            mock.patch.object(
                dnscryptctl,
                "apply_changes",
                side_effect=ValueError("reload failed"),
            ),
            mock.patch.object(dnscryptctl, "notify") as notify,
        ):
            self.assertFalse(dnscryptctl.menu_apply())
        notify.assert_called_once_with(
            "dnscrypt-proxy apply failed", "Reload failed", "critical", 6000
        )

    def test_menu_remove_pattern_has_no_back_entry(self) -> None:
        (self.source / "allowed-names.txt").write_text(
            "example.com\n", encoding="utf-8"
        )
        with mock.patch.object(
            dnscryptctl, "fuzzel_select", side_effect=dnscryptctl.MenuClosed
        ) as select:
            self.assertEqual(
                dnscryptctl.menu_remove_pattern(
                    "allowed-names.txt", prompt="p", placeholder="x"
                ),
                "back",
            )
        self.assertEqual(select.call_args.args[0], ["example.com"])

    def test_menu_add_blocklist_source_flow(self) -> None:
        (self.source / "domains-blocklist.conf").write_text(
            "###################\n#   Advertising   #\n###################\n\n"
            "https://example.org/a.txt # [A] ads\n\n"
            "################\n#   Other   #\n################\n\n"
            "https://example.org/b.txt # [B] other\n",
            encoding="utf-8",
        )
        with (
            mock.patch.object(
                dnscryptctl,
                "fuzzel_select",
                return_value="Advertising",
            ) as select,
            mock.patch.object(
                dnscryptctl,
                "fuzzel_input",
                side_effect=["https://example.org/aa.txt", "[AA] ads"],
            ) as fuzzel_input,
            mock.patch.object(dnscryptctl, "offer_apply", return_value="back"),
        ):
            self.assertEqual(dnscryptctl.menu_add_blocklist_source(), "back")
        self.assertEqual(select.call_args.kwargs["prompt"], "dnscrypt-proxy section ")
        self.assertEqual(
            [call.kwargs["prompt"] for call in fuzzel_input.call_args_list],
            ["dnscrypt-proxy URL ", "dnscrypt-proxy comment "],
        )
        entries = dnscryptctl.parse_blocklist(
            (self.source / "domains-blocklist.conf").read_text(encoding="utf-8")
        )
        self.assertTrue(
            any(
                entry.url == "https://example.org/aa.txt"
                and entry.section == "Advertising"
                for entry in entries
            )
        )


class RenderPagerTests(unittest.TestCase):
    class TtyStdout(io.StringIO):
        def isatty(self) -> bool:
            return True

    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.source = Path(self.tempdir.name)
        (self.source / "base.toml").write_text(BASE, encoding="utf-8")
        (self.source / "private.toml").write_text(PRIVATE, encoding="utf-8")
        (self.source / "allowed-names.txt").write_text(
            "example.com\n", encoding="utf-8"
        )
        self.env = mock.patch.dict(os.environ, {"DNSCRYPTCTL_SOURCE": str(self.source)})
        self.env.start()
        self.addCleanup(self.env.stop)
        self.rendered = dnscryptctl.collect_files()[dnscryptctl.CONFIG_NAME].decode(
            "utf-8"
        )

    def test_render_pages_with_bat_preferred(self) -> None:
        tty = self.TtyStdout()
        result = mock.Mock(returncode=0)

        def which(name: str) -> str | None:
            return "/usr/bin/bat" if name == "bat" else "/usr/bin/less"

        with (
            mock.patch.object(dnscryptctl.sys, "stdout", tty),
            mock.patch.object(
                dnscryptctl.shutil,
                "get_terminal_size",
                return_value=mock.Mock(columns=80, lines=2),
            ),
            mock.patch.object(dnscryptctl.shutil, "which", side_effect=which),
            mock.patch.object(
                dnscryptctl.subprocess, "run", return_value=result
            ) as run,
        ):
            code = dnscryptctl.main(["render"])
        self.assertEqual(code, 0)
        run.assert_called_once()
        command = run.call_args.args[0]
        self.assertEqual(command[0], "/usr/bin/bat")
        self.assertIn("--language=toml", command)
        self.assertIn("--file-name=dnscrypt-proxy.toml", command)
        self.assertIn("--wrap=never", command)
        self.assertIn("--paging=always", command)
        self.assertIn("less -RS -+F", command)
        self.assertEqual(run.call_args.kwargs["input"], self.rendered)
        self.assertEqual(tty.getvalue(), "")

    def test_render_falls_back_to_less_without_bat(self) -> None:
        tty = self.TtyStdout()
        result = mock.Mock(returncode=0)

        def which(name: str) -> str | None:
            return "/usr/bin/less" if name == "less" else None

        with (
            mock.patch.object(dnscryptctl.sys, "stdout", tty),
            mock.patch.object(
                dnscryptctl.shutil,
                "get_terminal_size",
                return_value=mock.Mock(columns=80, lines=2),
            ),
            mock.patch.object(dnscryptctl.shutil, "which", side_effect=which),
            mock.patch.object(
                dnscryptctl.subprocess, "run", return_value=result
            ) as run,
        ):
            code = dnscryptctl.main(["render"])
        self.assertEqual(code, 0)
        run.assert_called_once()
        self.assertEqual(run.call_args.args[0], ["/usr/bin/less", "-R", "-+F"])
        self.assertEqual(run.call_args.kwargs["input"], self.rendered)

    def test_render_explicit_pager(self) -> None:
        result = mock.Mock(returncode=0)
        with mock.patch.object(
            dnscryptctl.subprocess, "run", return_value=result
        ) as run:
            code = dnscryptctl.main(["render", "--pager", "cat -n"])
        self.assertEqual(code, 0)
        run.assert_called_once()
        self.assertEqual(run.call_args.args[0], ["cat", "-n"])
        self.assertEqual(run.call_args.kwargs["input"], self.rendered)

    def test_render_no_pager_and_fitting_output_print_directly(self) -> None:
        for extra, height in ((["--no-pager"], 2), ([], 100)):
            with self.subTest(extra=extra, height=height):
                tty = self.TtyStdout()
                with (
                    mock.patch.object(dnscryptctl.sys, "stdout", tty),
                    mock.patch.object(
                        dnscryptctl.shutil,
                        "get_terminal_size",
                        return_value=mock.Mock(columns=80, lines=height),
                    ),
                    mock.patch.object(
                        dnscryptctl.shutil, "which", return_value="/usr/bin/less"
                    ),
                    mock.patch.object(dnscryptctl.subprocess, "run") as run,
                ):
                    code = dnscryptctl.main(["render", *extra])
                self.assertEqual(code, 0)
                run.assert_not_called()
                self.assertEqual(tty.getvalue(), self.rendered)


if __name__ == "__main__":
    unittest.main()
