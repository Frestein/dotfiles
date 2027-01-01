# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the Git signing hooks."""

from __future__ import annotations

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SIGNING_CHECK = REPO_ROOT / "scripts" / "check-commit-signing.py"
SIGNATURE_CHECK = REPO_ROOT / "scripts" / "check-commit-signatures.py"


def git_env() -> dict[str, str]:
    env = {
        key: value
        for key, value in os.environ.items()
        if not key.startswith(("GIT_", "GNUPGHOME"))
    }
    env.update(
        {
            "GIT_CONFIG_GLOBAL": os.devnull,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_TERMINAL_PROMPT": "0",
        }
    )
    return env


def git(cwd: Path, *args: str, env: dict[str, str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        cwd=cwd,
        check=False,
        capture_output=True,
        encoding="utf-8",
        env=env,
        text=True,
    )


class SigningCheckTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / "repo"
        self.repo.mkdir()
        self.env = git_env()
        self.assertEqual(
            git(self.repo, "init", "-q", "-b", "main", env=self.env).returncode, 0
        )
        self.assertEqual(
            git(self.repo, "config", "user.name", "Test", env=self.env).returncode, 0
        )
        self.assertEqual(
            git(
                self.repo,
                "config",
                "user.email",
                "test@example.com",
                env=self.env,
            ).returncode,
            0,
        )

    def test_commit_signing_config_is_required(self) -> None:
        result = subprocess.run(
            [str(SIGNING_CHECK)],
            cwd=self.repo,
            check=False,
            capture_output=True,
            encoding="utf-8",
            env=self.env,
            text=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("commit signing is disabled", result.stderr)

        git(self.repo, "config", "commit.gpgsign", "true", env=self.env)
        result = subprocess.run(
            [str(SIGNING_CHECK)],
            cwd=self.repo,
            check=False,
            capture_output=True,
            encoding="utf-8",
            env=self.env,
            text=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("user.signingkey is not configured", result.stderr)

        git(self.repo, "config", "user.signingkey", "test@example.com", env=self.env)
        result = subprocess.run(
            [str(SIGNING_CHECK)],
            cwd=self.repo,
            check=False,
            capture_output=True,
            encoding="utf-8",
            env=self.env,
            text=True,
        )
        self.assertEqual(result.returncode, 0)

    def test_unsigned_commit_is_rejected(self) -> None:
        (self.repo / "file").write_text("content\n", encoding="utf-8")
        git(self.repo, "add", "file", env=self.env)
        commit = git(
            self.repo,
            "-c",
            "commit.gpgsign=false",
            "commit",
            "-qm",
            "unsigned",
            env=self.env,
        )
        self.assertEqual(commit.returncode, 0)
        sha = git(self.repo, "rev-parse", "HEAD", env=self.env).stdout.strip()
        line = f"refs/heads/main {sha} refs/heads/main {'0' * 40}\n"
        result = subprocess.run(
            [str(SIGNATURE_CHECK)],
            cwd=self.repo,
            check=False,
            capture_output=True,
            encoding="utf-8",
            env=self.env,
            input=line,
            text=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(sha, result.stderr)


if __name__ == "__main__":
    unittest.main()
