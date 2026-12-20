# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the chezmoi watcher worktree checks."""

import importlib.machinery
import importlib.util
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_local" / "libexec" / "executable_chezmoi-watcher"
loader = importlib.machinery.SourceFileLoader("chezmoi_watcher", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
watcher = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = watcher
loader.exec_module(watcher)


def completed(
    args: list[str],
    returncode: int = 0,
    stdout: str = "",
    stderr: str = "",
) -> subprocess.CompletedProcess[str]:
    return subprocess.CompletedProcess(args, returncode, stdout, stderr)


class LinkedWorktreeTests(unittest.TestCase):
    def test_parse_worktree_paths(self) -> None:
        output = (
            "worktree /repo/main\n"
            "HEAD abc\n"
            "branch refs/heads/main\n"
            "\n"
            "worktree /worktrees/feature one\n"
            "HEAD def\n"
            "detached\n"
        )
        self.assertEqual(
            watcher.parse_worktree_paths(output),
            [Path("/repo/main"), Path("/worktrees/feature one")],
        )

    def test_linked_worktrees_excludes_main(self) -> None:
        source = Path("/repo/home")
        linked = Path("/worktrees/feature")
        chezmoi_calls = []

        def fake_chezmoi(*args: str) -> subprocess.CompletedProcess[str]:
            chezmoi_calls.append(args)
            if args == ("source-path",):
                return completed(list(args), stdout=f"{source}\n")
            raise AssertionError(f"unexpected chezmoi args: {args}")

        def fake_run(
            cmd: list[str], *, capture: bool = False
        ) -> subprocess.CompletedProcess[str]:
            self.assertEqual(
                cmd,
                ["git", "-C", str(source), "worktree", "list", "--porcelain"],
            )
            self.assertTrue(capture)
            return completed(
                cmd,
                stdout=(
                    "worktree /repo\n"
                    "HEAD abc\n"
                    "branch refs/heads/main\n"
                    "\n"
                    f"worktree {linked}\n"
                    "HEAD def\n"
                    "detached\n"
                ),
            )

        with (
            mock.patch.object(watcher, "run_chezmoi", side_effect=fake_chezmoi),
            mock.patch.object(watcher, "run", side_effect=fake_run),
        ):
            result = watcher.linked_worktrees()

        self.assertEqual(result, [linked])
        self.assertEqual(chezmoi_calls, [("source-path",)])

    def test_linked_worktrees_returns_empty_on_failure(self) -> None:
        with mock.patch.object(
            watcher,
            "run_chezmoi",
            return_value=completed(["source-path"], returncode=1),
        ):
            self.assertEqual(watcher.linked_worktrees(), [])


class MatchingWorktreeTests(unittest.TestCase):
    def test_checks_worktrees_until_match(self) -> None:
        target = Path("/home/user/.config/app/config")
        first = Path("/worktrees/first")
        second = Path("/worktrees/second")
        calls = []

        def fake_chezmoi(*args: str) -> subprocess.CompletedProcess[str]:
            calls.append(args)
            returncode = 1 if args[1] == str(first) else 0
            return completed(list(args), returncode=returncode)

        with (
            mock.patch.object(
                watcher, "linked_worktrees", return_value=[first, second]
            ),
            mock.patch.object(watcher, "run_chezmoi", side_effect=fake_chezmoi),
        ):
            result = watcher.matching_worktree(target)

        self.assertEqual(result, second)
        self.assertEqual(
            calls,
            [
                ("--source", str(first), "verify", str(target)),
                ("--source", str(second), "verify", str(target)),
            ],
        )

    def test_returns_none_when_no_worktree_matches(self) -> None:
        target = Path("/home/user/.config/app/config")
        worktrees = [Path("/worktrees/first"), Path("/worktrees/second")]
        calls = []

        def fake_chezmoi(*args: str) -> subprocess.CompletedProcess[str]:
            calls.append(args)
            return completed(list(args), returncode=1)

        with (
            mock.patch.object(watcher, "linked_worktrees", return_value=worktrees),
            mock.patch.object(watcher, "run_chezmoi", side_effect=fake_chezmoi),
        ):
            result = watcher.matching_worktree(target)

        self.assertIsNone(result)
        self.assertEqual(
            calls,
            [
                ("--source", str(worktree), "verify", str(target))
                for worktree in worktrees
            ],
        )


class ProcessWorktreeTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.home = Path(self.tempdir.name).resolve()
        patcher = mock.patch.object(watcher, "HOME", self.home)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.changed = self.home / ".config" / "app" / "config"
        self.changed.parent.mkdir(parents=True)
        self.changed.write_text("value\n")
        self.rel = self.changed.relative_to(self.home)
        self.worktree = Path("/worktrees/feature")

    def run_process(
        self,
        *,
        main_verify: int,
        worktree_verify: int,
        source: str = "/repo/home/source\n",
        managed: str = "",
    ) -> tuple[list[tuple[str, ...]], mock.Mock, list[str]]:
        calls: list[tuple[str, ...]] = []

        def fake_chezmoi(*args: str) -> subprocess.CompletedProcess[str]:
            calls.append(args)
            if args == ("source-path", str(self.changed)):
                return completed(list(args), stdout=source)
            if args == ("verify", str(self.changed)):
                return completed(list(args), returncode=main_verify)
            if args == (
                "--source",
                str(self.worktree),
                "verify",
                str(self.changed),
            ):
                return completed(list(args), returncode=worktree_verify)
            if args in (
                ("re-add", str(self.rel)),
                ("add", str(self.rel)),
            ):
                return completed(list(args))
            if args == ("managed",):
                return completed(list(args), stdout=managed)
            raise AssertionError(f"unexpected chezmoi args: {args}")

        notify = mock.Mock()
        with (
            mock.patch.object(watcher, "run_chezmoi", side_effect=fake_chezmoi),
            mock.patch.object(watcher, "notify", notify),
            mock.patch.object(
                watcher, "linked_worktrees", return_value=[self.worktree]
            ),
            self.assertLogs(watcher.log, level="DEBUG") as logs,
        ):
            watcher.process(
                self.changed,
                [watcher.WatchTarget(self.changed, False)],
                [],
                [],
                {},
            )
        return calls, notify, logs.output

    def test_skips_target_matching_worktree(self) -> None:
        calls, notify, logs = self.run_process(main_verify=1, worktree_verify=0)

        self.assertIn(
            (
                "--source",
                str(self.worktree),
                "verify",
                str(self.changed),
            ),
            calls,
        )
        self.assertNotIn(("re-add", str(self.rel)), calls)
        self.assertNotIn(("add", str(self.rel)), calls)
        notify.assert_not_called()
        self.assertTrue(any("target matches worktree" in line for line in logs))

    def test_re_adds_when_no_worktree_matches(self) -> None:
        calls, notify, logs = self.run_process(main_verify=1, worktree_verify=1)

        self.assertIn(("re-add", str(self.rel)), calls)
        notify.assert_called_once_with("normal", f"File {self.rel} updated")
        self.assertTrue(any("Updated" in line for line in logs))

    def test_skips_add_when_unmanaged_target_matches_worktree(self) -> None:
        calls, notify, logs = self.run_process(
            main_verify=1,
            worktree_verify=0,
            source="",
        )

        self.assertIn(
            (
                "--source",
                str(self.worktree),
                "verify",
                str(self.changed),
            ),
            calls,
        )
        self.assertNotIn(("add", str(self.rel)), calls)
        self.assertNotIn(("re-add", str(self.rel)), calls)
        notify.assert_not_called()
        self.assertTrue(any("target matches worktree" in line for line in logs))

    def test_adds_when_unmanaged_target_matches_no_worktree(self) -> None:
        calls, notify, logs = self.run_process(
            main_verify=1,
            worktree_verify=1,
            source="",
        )

        self.assertIn(("add", str(self.rel)), calls)
        notify.assert_called_once_with("normal", f"File {self.rel} added")
        self.assertTrue(any("Added" in line for line in logs))


if __name__ == "__main__":
    unittest.main()
