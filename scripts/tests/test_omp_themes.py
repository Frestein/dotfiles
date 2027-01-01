# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the terminal Oh My Posh theme."""

from __future__ import annotations

import getpass
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
THEME = (
    REPO_ROOT / "home" / "dot_config" / "oh-my-posh" / "themes" / "brackets.omp.toml"
)
OMP = shutil.which("oh-my-posh")

ICON_WORKING = "\U000f11e8"
ICON_STAGED = "\U000f0e29"
ICON_STASH = "\U000f120e"
ICON_WORKTREE = "\U000f13d2"


def clean_env(extra: dict[str, str] | None = None) -> dict[str, str]:
    env = {
        key: value
        for key, value in os.environ.items()
        if not key.startswith(("POSH_", "GIT_"))
        and key not in ("FISH__BIND_MODE", "SSH_CONNECTION", "SSH_CLIENT")
    }
    env.update(extra or {})
    return env


def run_omp(
    prompt: str,
    *,
    shell: str,
    cwd: str | Path,
    extra: list[str] | None = None,
    env: dict[str, str] | None = None,
    width: int = 120,
) -> str:
    result = subprocess.run(
        [
            OMP,
            "print",
            prompt,
            "--config",
            str(THEME),
            "--shell",
            shell,
            "--terminal-width",
            str(width),
            "--pwd",
            str(cwd),
            "--plain",
            *(extra or []),
        ],
        check=True,
        capture_output=True,
        encoding="utf-8",
        env=clean_env(env),
        text=True,
    )
    return result.stdout


def run_git(cwd: Path, *args: str) -> None:
    subprocess.run(
        ["git", *args],
        cwd=cwd,
        check=True,
        capture_output=True,
        env=clean_env(),
        text=True,
    )


@unittest.skipUnless(OMP, "oh-my-posh is required")
class OhMyPoshThemeTests(unittest.TestCase):
    def test_fish_prompt_and_right_prompt(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            prompt = run_omp(
                "primary",
                shell="fish",
                cwd=directory,
                env={"FISH__BIND_MODE": "insert"},
            )
            lines = prompt.splitlines()
            self.assertEqual(len(lines), 2)
            self.assertTrue(lines[1].startswith("[I] "))
            right = run_omp("right", shell="fish", cwd=directory)
            self.assertTrue(right.startswith(f"[{getpass.getuser()}]"))

    def test_bash_leaves_mode_to_readline(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            prompt = run_omp(
                "primary",
                shell="bash",
                cwd=directory,
                env={"FISH__BIND_MODE": "insert"},
            )
            lines = prompt.splitlines()
            self.assertEqual(len(lines), 2)
            self.assertEqual(lines[1], " \u200b")
            self.assertNotIn("[I]", prompt)

    def test_git_status_icons_and_counts(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            work = root / "work"
            remote = root / "remote.git"
            linked = root / "linked"

            work.mkdir()
            run_git(work, "init", "-q", "-b", "main")
            run_git(work, "config", "user.email", "test@example.com")
            run_git(work, "config", "user.name", "Test")
            run_git(work, "config", "commit.gpgsign", "false")
            (work / "a").write_text("a\n", encoding="utf-8")
            run_git(work, "add", "a")
            run_git(work, "commit", "-qm", "init")
            run_git(root, "init", "-q", "--bare", str(remote))
            run_git(work, "remote", "add", "origin", str(remote))
            run_git(work, "push", "-q", "-u", "origin", "main")

            clean = run_omp(
                "primary",
                shell="fish",
                cwd=work,
                env={"FISH__BIND_MODE": "insert"},
            ).splitlines()[0]
            for icon in (ICON_WORKING, ICON_STAGED, ICON_STASH, ICON_WORKTREE):
                self.assertNotIn(icon, clean)

            (work / "a").write_text("stashed\n", encoding="utf-8")
            run_git(work, "stash", "push", "-q", "-m", "test")
            run_git(work, "commit", "--allow-empty", "-qm", "ahead")
            run_git(work, "worktree", "add", "-q", "-b", "wt2", str(linked))
            (work / "a").write_text("dirty\n", encoding="utf-8")
            (work / "untracked").write_text("u\n", encoding="utf-8")
            (work / "c").write_text("staged\n", encoding="utf-8")
            run_git(work, "add", "c")

            prompt = run_omp(
                "primary",
                shell="fish",
                cwd=work,
                env={"FISH__BIND_MODE": "insert"},
            ).splitlines()[0]
            self.assertIn("↑ 1", prompt)
            self.assertIn(f"{ICON_WORKING} 2", prompt)
            self.assertIn(f"{ICON_STAGED} 1", prompt)
            self.assertIn(f"{ICON_STASH} 1", prompt)
            self.assertIn(f"{ICON_WORKTREE} 1", prompt)

    def test_execution_time_threshold(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            hidden = run_omp(
                "primary",
                shell="fish",
                cwd=directory,
                env={"FISH__BIND_MODE": "insert"},
                extra=["--status", "1", "--execution-time", "500"],
            )
            self.assertNotIn("500ms", hidden)
            shown = run_omp(
                "primary",
                shell="fish",
                cwd=directory,
                env={"FISH__BIND_MODE": "insert"},
                extra=["--status", "1", "--execution-time", "2500"],
            )
            self.assertIn("[2s]", shown)
            self.assertNotIn("2.5s", shown)

    def test_narrow_terminal_hides_right_context(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            user = getpass.getuser()
            narrow = run_omp(
                "primary",
                shell="bash",
                cwd=directory,
                extra=["--job-count", "2"],
                width=30,
            ).splitlines()
            self.assertEqual(len(narrow), 2)
            self.assertNotIn(f"[{user}]", narrow[0])
            wide = run_omp(
                "primary",
                shell="bash",
                cwd=directory,
                extra=["--job-count", "2"],
                width=80,
            ).splitlines()
            self.assertIn("󰦖 2", wide[0])
            self.assertIn(f"[{user}]", wide[0])


if __name__ == "__main__":
    unittest.main()
