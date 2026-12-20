# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the chezmoi target-name alias generator."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "scripts" / "worktree-links.py"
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


def write(path: Path, text: str = "value\n") -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


class WorktreeLinksTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.repo = Path(self.tempdir.name) / "repo"
        self.repo.mkdir()
        git(self.repo, "init", "-b", "main")
        git(self.repo, "config", "user.email", "test@example.com")
        git(self.repo, "config", "user.name", "Test")
        git(self.repo, "config", "commit.gpgsign", "false")
        write(self.repo / ".chezmoiroot", "home\n")
        write(self.repo / "home/dot_config/app/dot_luarc.json")
        write(self.repo / "home/dot_config/app/dot_stylua.toml")
        write(self.repo / "home/dot_config/app/dot_gitignore")
        write(self.repo / "home/dot_config/app/private_config.toml")
        write(self.repo / "home/dot_config/app/plain.toml")
        write(self.repo / "home/dot_config/app/executable_script")
        write(self.repo / "home/dot_config/app/private_secret.toml.asc")
        write(self.repo / "home/dot_config/app/config.py.tmpl")
        write(self.repo / "home/dot_config/space dir/dot_typos.toml")
        write(self.repo / "home/dot_bashrc")
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-m", "initial")

    def run_links(self) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(SCRIPT)],
            cwd=self.repo,
            check=False,
            text=True,
            capture_output=True,
            env=ENV,
        )

    def test_creates_ignored_target_aliases(self) -> None:
        result = self.run_links()

        self.assertEqual(result.returncode, 0, result.stderr)
        app = self.repo / "home" / "dot_config" / "app"
        self.assertEqual(os.readlink(app / ".luarc.json"), "dot_luarc.json")
        self.assertEqual(os.readlink(app / ".stylua.toml"), "dot_stylua.toml")
        spaced = self.repo / "home" / "dot_config" / "space dir"
        self.assertEqual(os.readlink(spaced / ".typos.toml"), "dot_typos.toml")
        self.assertFalse((app / "config.toml").exists())
        self.assertFalse((app / "script").exists())
        self.assertFalse((app / "secret.toml").exists())
        self.assertFalse((app / ".gitignore").exists())
        self.assertFalse((app / "config.py").exists())
        self.assertFalse((self.repo / "home" / ".bashrc").exists())
        self.assertEqual(git(self.repo, "status", "--porcelain"), "")

    def test_is_idempotent_and_cleans_stale_alias(self) -> None:
        first = self.run_links()
        self.assertEqual(first.returncode, 0, first.stderr)

        second = self.run_links()
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertEqual(
            os.readlink(self.repo / "home/dot_config/app/.stylua.toml"),
            "dot_stylua.toml",
        )

        git(self.repo, "rm", "home/dot_config/app/dot_stylua.toml")
        third = self.run_links()
        self.assertEqual(third.returncode, 0, third.stderr)
        self.assertFalse((self.repo / "home/dot_config/app/.stylua.toml").is_symlink())

    def test_removes_non_hidden_alias_from_previous_manifest(self) -> None:
        app = self.repo / "home" / "dot_config" / "app"
        stale = app / "config.toml"
        stale.symlink_to("private_config.toml")
        manifest = self.repo / ".git" / "chezmoi-links"
        manifest.write_text(
            '{"home/dot_config/app/config.toml": '
            '"home/dot_config/app/private_config.toml"}\n'
        )

        result = self.run_links()

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(stale.is_symlink())
        self.assertFalse(stale.exists())
        self.assertEqual(git(self.repo, "status", "--porcelain"), "")

    def test_cleans_removed_aliases_from_exclude(self) -> None:
        exclude = self.repo / ".git" / "info" / "exclude"
        exclude.write_text("# keep\n")
        self.assertEqual(self.run_links().returncode, 0)
        content = exclude.read_text()
        self.assertIn("# keep\n", content)
        self.assertIn(".stylua.toml", content)

        git(self.repo, "rm", "home/dot_config/app/dot_stylua.toml")
        result = self.run_links()

        self.assertEqual(result.returncode, 0, result.stderr)
        content = exclude.read_text()
        self.assertIn("# keep\n", content)
        self.assertIn(".luarc.json", content)
        self.assertNotIn(".stylua.toml", content)

    def test_repairs_managed_symlink_target(self) -> None:
        app = self.repo / "home" / "dot_config" / "app"
        write(app / "dot_other", "source\n")
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-m", "add hidden config")
        alias = app / ".other"
        alias.symlink_to("dot_old")
        manifest = self.repo / ".git" / "chezmoi-links"
        manifest.write_text(
            json.dumps({"home/dot_config/app/.other": ("home/dot_config/app/dot_old")})
            + "\n"
        )

        result = self.run_links()

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(os.readlink(alias), "dot_other")

    def test_refuses_to_overwrite_unmanaged_symlink(self) -> None:
        app = self.repo / "home" / "dot_config" / "app"
        write(app / "dot_other", "source\n")
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-m", "add hidden config")
        alias = app / ".other"
        alias.symlink_to("dot_luarc.json")

        result = self.run_links()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("already exists", result.stderr)
        self.assertEqual(os.readlink(alias), "dot_luarc.json")

    def test_refuses_to_overwrite_unmanaged_file(self) -> None:
        app = self.repo / "home" / "dot_config" / "app"
        write(app / ".other", "keep\n")
        write(app / "dot_other", "source\n")
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-m", "conflict")

        result = self.run_links()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("already exists", result.stderr)
        self.assertEqual((app / ".other").read_text(), "keep\n")


if __name__ == "__main__":
    unittest.main()
