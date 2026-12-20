# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Regression tests for the commit message checker."""

import importlib.util
import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[1] / "check-commit-body.py"
spec = importlib.util.spec_from_file_location("check_commit_body", SCRIPT)
check_commit_body = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check_commit_body)
check_message = check_commit_body.check_message

CUT_LINE = check_commit_body.CUT_LINE
SCISSORS = f"# {CUT_LINE}"
LONG_LINE = "x" * 73
FULL_LINE = "x" * 72


class CheckMessageTests(unittest.TestCase):
    def test_long_body_line_is_reported_with_original_number(self) -> None:
        text = f"subject\n\n{LONG_LINE}\n"
        self.assertEqual(check_message(text), [(3, 73)])

    def test_verbose_diff_below_scissors_is_ignored(self) -> None:
        text = (
            f"subject\n\nshort body\n\n{SCISSORS}\ndiff --git a/f b/f\n+{LONG_LINE}\n"
        )
        self.assertEqual(check_message(text), [])

    def test_comment_lines_are_ignored(self) -> None:
        text = f"subject\n\n#{LONG_LINE}\nshort\n"
        self.assertEqual(check_message(text), [])

    def test_indented_comment_is_checked(self) -> None:
        text = f"subject\n\n  #{LONG_LINE}\n"
        self.assertEqual(check_message(text), [(3, 76)])

    def test_short_scissors_does_not_cut(self) -> None:
        text = f"subject\n\n# ----- >8 -----\n{LONG_LINE}\n"
        self.assertEqual(check_message(text), [(4, 73)])

    def test_indented_scissors_does_not_cut(self) -> None:
        text = f"subject\n\n  {SCISSORS}\n{LONG_LINE}\n"
        self.assertEqual(check_message(text), [(4, 73)])

    def test_url_lines_are_ignored(self) -> None:
        text = f"subject\n\nhttps://example.com/{LONG_LINE}\n"
        self.assertEqual(check_message(text), [])

    def test_url_subject_does_not_hide_body(self) -> None:
        text = f"https://example.com/\n\n{LONG_LINE}\n"
        self.assertEqual(check_message(text), [(3, 73)])

    def test_long_url_subject_is_checked(self) -> None:
        url = f"https://example.com/{LONG_LINE}"
        text = f"{url}\n\nshort\n"
        self.assertEqual(check_message(text), [(1, len(url))])

    def test_trailing_whitespace_does_not_count_toward_width(self) -> None:
        text = f"subject\n\n{FULL_LINE}   \n"
        self.assertEqual(check_message(text), [])

    def test_subject_width_is_checked(self) -> None:
        self.assertEqual(check_message(f"{LONG_LINE}\n\nshort\n"), [(1, 73)])

    def test_full_width_subject_passes(self) -> None:
        self.assertEqual(check_message(f"{FULL_LINE}\n\nshort\n"), [])

    def test_subject_line_number_after_comments(self) -> None:
        text = f"# comment\n{LONG_LINE}\n\nshort\n"
        self.assertEqual(check_message(text), [(2, 73)])

    def test_custom_comment_char(self) -> None:
        text = f"subject\n\n; comment\n{LONG_LINE}\n"
        self.assertEqual(check_message(text, ";"), [(4, 73)])

    def test_comment_string(self) -> None:
        text = f"subject\n\n// comment\n{LONG_LINE}\n"
        self.assertEqual(check_message(text, "//"), [(4, 73)])

    def test_auto_comment_from_scissors(self) -> None:
        text = f"subject\n\n; comment\n; {CUT_LINE}\n{LONG_LINE}\n"
        self.assertEqual(check_message(text, None), [])

    def test_auto_without_scissors_is_conservative(self) -> None:
        text = f"subject\n\n;{LONG_LINE}\n"
        self.assertEqual(check_message(text, None), [])


class ConfigTests(unittest.TestCase):
    def test_comment_string_wins(self) -> None:
        values = {"core.commentString": "//", "core.commentChar": ";"}
        with mock.patch.object(
            check_commit_body,
            "git_config",
            side_effect=lambda name: values.get(name, ""),
        ):
            self.assertEqual(check_commit_body.configured_comment_prefix(), "//")

    def test_auto_returns_none(self) -> None:
        values = {"core.commentChar": "auto"}
        with mock.patch.object(
            check_commit_body,
            "git_config",
            side_effect=lambda name: values.get(name, ""),
        ):
            self.assertIsNone(check_commit_body.configured_comment_prefix())

    def test_default_comment(self) -> None:
        with mock.patch.object(check_commit_body, "git_config", return_value=""):
            self.assertEqual(check_commit_body.configured_comment_prefix(), "#")


class GitBufferTests(unittest.TestCase):
    def test_real_verbose_buffer_is_accepted(self) -> None:
        with tempfile.TemporaryDirectory(prefix="commit-body-test-") as directory:
            root = Path(directory)
            repo = root / "repo"
            repo.mkdir()
            env = {
                key: value
                for key, value in os.environ.items()
                if not key.startswith("GIT_")
            }
            env.update(
                GIT_CONFIG_NOSYSTEM="1",
                HOME=str(root),
                GIT_EDITOR="true",
            )
            subprocess.run(["git", "init", "-q"], cwd=repo, env=env, check=True)
            (repo / "file").write_text("content\n", encoding="utf-8")
            subprocess.run(["git", "add", "file"], cwd=repo, env=env, check=True)
            subprocess.run(
                [
                    "git",
                    "-c",
                    "user.name=Test",
                    "-c",
                    "user.email=test@example.com",
                    "-c",
                    "commit.gpgsign=false",
                    "commit",
                    "-q",
                    "--no-verify",
                    "--verbose",
                    "--edit",
                    "-m",
                    "subject",
                    "-m",
                    "body",
                ],
                cwd=repo,
                env=env,
                check=True,
            )

            raw = (repo / ".git" / "COMMIT_EDITMSG").read_text(encoding="utf-8")

            self.assertIn("diff --git", raw)
            self.assertEqual(check_message(raw), [])


if __name__ == "__main__":
    unittest.main()
