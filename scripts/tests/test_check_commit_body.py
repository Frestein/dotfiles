"""Regression tests for the commit body checker."""

import importlib.util
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "check-commit-body.py"
spec = importlib.util.spec_from_file_location("check_commit_body", SCRIPT)
check_commit_body = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check_commit_body)
check_message = check_commit_body.check_message

SCISSORS = "# ------------------------ >8 ------------------------"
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

    def test_url_lines_are_ignored(self) -> None:
        text = f"subject\n\nhttps://example.com/{LONG_LINE}\n"
        self.assertEqual(check_message(text), [])

    def test_trailing_whitespace_does_not_count_toward_width(self) -> None:
        text = f"subject\n\n{FULL_LINE}   \n"
        self.assertEqual(check_message(text), [])

    def test_subject_width_is_not_checked(self) -> None:
        self.assertEqual(check_message(f"{LONG_LINE}\n\nshort\n"), [])

    def test_custom_comment_char(self) -> None:
        scissors = "; ------------------------ >8 ------------------------"
        text = f";subject\n\n;{LONG_LINE}\nshort\n\n{scissors}\n+{LONG_LINE}\n"
        self.assertEqual(check_message(text, ";"), [])


if __name__ == "__main__":
    unittest.main()
