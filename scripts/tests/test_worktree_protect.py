# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the linked worktree protected-path helper."""

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "scripts" / "worktree-protect.py"
PROTECTED = "home/dot_config/private_YouTube Music/encrypted_config.json.asc"
PLAIN = "home/plain.txt"
OTHER = "home/other.txt"
ENV = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
ENV.update(
    {
        "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_SYSTEM": "/dev/null",
        "GIT_TERMINAL_PROMPT": "0",
    }
)


def git(cwd: Path, *args: str) -> str:
    result = subprocess.run(
        ["git", *args],
        cwd=cwd,
        check=False,
        text=True,
        capture_output=True,
        env=ENV,
    )
    if result.returncode != 0:
        raise AssertionError(
            f"git {' '.join(args)} failed: {result.stderr or result.stdout}"
        )
    return result.stdout


def run_script(cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(SCRIPT)],
        cwd=cwd,
        check=False,
        text=True,
        capture_output=True,
        env=ENV,
    )


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


class WorktreeProtectTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.root = Path(self.tempdir.name)
        self.main = self.root / "main"
        self.main.mkdir()
        git(self.main, "init", "-b", "main")
        git(self.main, "config", "user.email", "test@example.com")
        git(self.main, "config", "user.name", "Test")
        git(self.main, "config", "commit.gpgsign", "false")
        write(self.main / PROTECTED, "committed\n")
        write(self.main / PLAIN, "plain\n")
        write(self.main / OTHER, "other\n")
        git(self.main, "add", "-A")
        git(self.main, "commit", "-m", "initial")
        git(self.main, "update-index", "--skip-worktree", "--", PROTECTED)
        write(self.main / PROTECTED, "runtime-local\n")

    def add_worktree(self) -> Path:
        linked = self.root / "linked"
        git(self.main, "worktree", "add", "-b", "linked", str(linked))
        return linked

    def assert_protected_hidden(self, linked: Path) -> None:
        self.assertFalse((linked / PROTECTED).exists())
        self.assertEqual(
            git(linked, "status", "--porcelain", "--untracked-files=no"), ""
        )
        output = git(linked, "ls-files", "-v", "-z", "--", PROTECTED)
        self.assertTrue(output.startswith("S "))

    def test_main_worktree_is_unchanged(self) -> None:
        result = run_script(self.main)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("nothing to do", result.stdout)
        self.assertEqual((self.main / PROTECTED).read_text(), "runtime-local\n")
        output = git(self.main, "ls-files", "-v", "-z", "--", PROTECTED)
        self.assertTrue(output.startswith("S "))

    def test_linked_worktree_removes_protected_source_and_marks_it(self) -> None:
        linked = self.add_worktree()
        self.assertEqual((linked / PROTECTED).read_text(), "committed\n")

        result = run_script(linked)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_protected_hidden(linked)
        self.assertEqual((linked / PLAIN).read_text(), "plain\n")
        self.assertEqual((self.main / PROTECTED).read_text(), "runtime-local\n")
        output = git(self.main, "ls-files", "-v", "-z", "--", PROTECTED)
        self.assertTrue(output.startswith("S "))

    def test_linked_worktree_is_idempotent(self) -> None:
        linked = self.add_worktree()
        first = run_script(linked)
        self.assertEqual(first.returncode, 0, first.stderr)

        second = run_script(linked)

        self.assertEqual(second.returncode, 0, second.stderr)
        self.assert_protected_hidden(linked)

    def test_modified_protected_source_is_not_removed(self) -> None:
        linked = self.add_worktree()
        write(linked / PROTECTED, "edited in worktree\n")

        result = run_script(linked)

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("local changes", result.stderr)
        self.assertEqual((linked / PROTECTED).read_text(), "edited in worktree\n")
        output = git(linked, "ls-files", "-v", "-z", "--", PROTECTED)
        self.assertTrue(output.startswith("H "))

    def test_staged_protected_source_is_not_removed(self) -> None:
        linked = self.add_worktree()
        write(linked / PROTECTED, "staged in worktree\n")
        git(linked, "add", PROTECTED)

        result = run_script(linked)

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("local changes", result.stderr)
        self.assertEqual((linked / PROTECTED).read_text(), "staged in worktree\n")

    def test_missing_protected_source_is_marked_hidden(self) -> None:
        linked = self.add_worktree()
        (linked / PROTECTED).unlink()

        result = run_script(linked)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_protected_hidden(linked)

    def test_paths_absent_from_linked_branch_are_ignored(self) -> None:
        linked = self.add_worktree()
        extra = "home/extra-protected.txt"
        write(self.main / extra, "extra\n")
        git(self.main, "add", extra)
        git(self.main, "commit", "-m", "add protected path")
        git(self.main, "update-index", "--skip-worktree", "--", extra)

        result = run_script(linked)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((linked / extra).exists())
        self.assert_protected_hidden(linked)

    def test_rebase_keeps_protected_source_hidden(self) -> None:
        linked = self.add_worktree()
        result = run_script(linked)
        self.assertEqual(result.returncode, 0, result.stderr)
        git(linked, "config", "user.email", "test@example.com")
        git(linked, "config", "user.name", "Test")
        write(linked / OTHER, "linked change\n")
        git(linked, "add", OTHER)
        git(linked, "commit", "-m", "linked change")
        write(self.main / PLAIN, "main change\n")
        git(self.main, "add", PLAIN)
        git(self.main, "commit", "-m", "main change")

        git(linked, "rebase", "main")

        self.assert_protected_hidden(linked)
        self.assertEqual((linked / OTHER).read_text(), "linked change\n")
        self.assertEqual((linked / PLAIN).read_text(), "main change\n")


if __name__ == "__main__":
    unittest.main()
