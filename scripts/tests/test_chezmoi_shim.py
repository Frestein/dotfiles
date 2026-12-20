# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the chezmoi worktree-apply shim."""

import json
import os
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SHIM = REPO_ROOT / "home" / "dot_local" / "bin" / "executable_chezmoi"
SHIM_DIR = SHIM.parent
ENV = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
ENV.update(
    {
        "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_SYSTEM": "/dev/null",
        "GIT_TERMINAL_PROMPT": "0",
    }
)

FAKE_CHEZMOI = """#!/usr/bin/env python3
import json
import os
import sys
from pathlib import Path

args = sys.argv[1:]
with Path(os.environ["FAKE_CHEZMOI_LOG"]).open("a") as log:
    log.write(json.dumps(args) + "\\n")
if "source-path" in args:
    if "--source" in args:
        root = Path(args[args.index("--source") + 1])
    else:
        root = Path(os.environ["FAKE_MAIN_ROOT"])
    target = args[-1] if args[-1] != "source-path" else ""
    mapping = json.loads(os.environ.get("FAKE_SOURCE_MAP", "{}"))
    print(root / mapping.get(target, "home/dot_config/app/config"))
"""


def git(cwd: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        cwd=cwd,
        check=False,
        text=True,
        capture_output=True,
        env=ENV,
    )


class ChezmoiShimTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(self.tempdir.cleanup)
        self.root = Path(self.tempdir.name).resolve()
        self.main = self.root / "main"
        self.main.mkdir()
        self.linked = self.root / "linked"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.log = self.root / "chezmoi.log"
        self.target = self.root / "home" / ".config" / "app" / "config"
        self.assert_run(git(self.main, "init", "-b", "main"))
        self.assert_run(git(self.main, "config", "user.email", "test@example.com"))
        self.assert_run(git(self.main, "config", "user.name", "Test"))
        self.assert_run(git(self.main, "config", "commit.gpgsign", "false"))
        source = self.main / "home" / "dot_config" / "app" / "config"
        source.parent.mkdir(parents=True)
        source.write_text("value\n")
        other = self.main / "home" / "dot_config" / "app" / "other"
        other.write_text("other\n")
        self.assert_run(git(self.main, "add", "-A"))
        self.assert_run(git(self.main, "commit", "-m", "initial"))
        self.assert_run(
            git(self.main, "worktree", "add", "-b", "feature", str(self.linked))
        )
        fake = self.bin / "chezmoi"
        fake.write_text(FAKE_CHEZMOI)
        fake.chmod(fake.stat().st_mode | stat.S_IXUSR)
        self.env = {
            **ENV,
            "PATH": os.pathsep.join(
                [str(SHIM_DIR), str(self.bin), os.environ.get("PATH", "")]
            ),
            "FAKE_CHEZMOI_LOG": str(self.log),
            "FAKE_MAIN_ROOT": str(self.main),
        }

    def assert_run(self, result: subprocess.CompletedProcess[str]) -> None:
        self.assertEqual(result.returncode, 0, result.stderr or result.stdout)

    def run_shim(
        self, *args: str, env: dict[str, str] | None = None
    ) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(SHIM), *args],
            cwd=self.main,
            check=False,
            text=True,
            capture_output=True,
            env={**self.env, **(env or {})},
        )

    def calls(self) -> list[list[str]]:
        if not self.log.exists():
            return []
        return [
            json.loads(line)
            for line in self.log.read_text().splitlines()
            if line.strip()
        ]

    def test_passthrough_non_apply_command(self) -> None:
        result = self.run_shim("status")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), [["status"]])

    def test_refuses_full_apply_from_linked_worktree(self) -> None:
        result = self.run_shim("--source", str(self.linked), "apply")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("full apply", result.stderr)
        self.assertEqual(self.calls(), [])

    def test_refuses_scope_expanding_flag(self) -> None:
        for flag in ("--include", "--exclude"):
            with self.subTest(flag=flag):
                result = self.run_shim(
                    "--source",
                    str(self.linked),
                    "apply",
                    flag,
                    "all",
                    str(self.target),
                )

                self.assertNotEqual(result.returncode, 0)
                self.assertIn("unsupported option", result.stderr)
                self.assertEqual(self.calls(), [])

    def test_refuses_unknown_global_option(self) -> None:
        result = self.run_shim(
            "--future-flag",
            "--source",
            str(self.linked),
            "apply",
            str(self.target),
        )

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("unsupported global option", result.stderr)
        self.assertEqual(self.calls(), [])

    def test_accepts_source_forms_and_separator(self) -> None:
        cases = [
            ("--source=" + str(self.linked), "apply", str(self.target)),
            ("-S" + str(self.linked), "apply", str(self.target)),
            ("apply", str(self.target), "--source", str(self.linked)),
            ("--source", str(self.linked), "apply", "--", str(self.target)),
        ]
        for args in cases:
            with self.subTest(args=args):
                if self.log.exists():
                    self.log.unlink()
                result = self.run_shim(*args)

                self.assertEqual(result.returncode, 0, result.stderr)
                apply_calls = [call for call in self.calls() if "apply" in call]
                self.assertEqual(apply_calls, [list(args)])

    def test_refuses_branch_behind_main(self) -> None:
        other = self.main / "home" / "dot_config" / "app" / "other"
        other.write_text("newer\n")
        self.assert_run(git(self.main, "add", other))
        self.assert_run(git(self.main, "commit", "-m", "advance main"))

        result = self.run_shim("--source", str(self.linked), "apply", str(self.target))

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("does not contain main HEAD", result.stderr)
        self.assertEqual(self.calls(), [])

    def test_refuses_protected_target(self) -> None:
        self.assert_run(
            git(
                self.main,
                "update-index",
                "--skip-worktree",
                "--",
                "home/dot_config/app/config",
            )
        )

        result = self.run_shim("--source", str(self.linked), "apply", str(self.target))

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("protected target", result.stderr)
        self.assertFalse(any(call and call[0] == "apply" for call in self.calls()))

    def test_refuses_directory_target_covering_protected_file(self) -> None:
        self.assert_run(
            git(
                self.main,
                "update-index",
                "--skip-worktree",
                "--",
                "home/dot_config/app/config",
            )
        )
        directory_target = self.target.parent
        mapping = json.dumps({str(directory_target): "home/dot_config/app"})

        result = self.run_shim(
            "--source",
            str(self.linked),
            "apply",
            str(directory_target),
            env={"FAKE_SOURCE_MAP": mapping},
        )

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("protected target", result.stderr)
        self.assertFalse(any(call and call[0] == "apply" for call in self.calls()))

    def test_refuses_apply_after_boolean_global_flag(self) -> None:
        for flag in ("-R", "--refresh-externals"):
            with self.subTest(flag=flag):
                result = self.run_shim(flag, "--source", str(self.linked), "apply")

                self.assertNotEqual(result.returncode, 0)
                self.assertIn("full apply", result.stderr)
                self.assertEqual(self.calls(), [])

    def test_guard_runs_after_boolean_global_flag(self) -> None:
        self.assert_run(
            git(
                self.main,
                "update-index",
                "--skip-worktree",
                "--",
                "home/dot_config/app/config",
            )
        )

        result = self.run_shim(
            "-R", "--source", str(self.linked), "apply", str(self.target)
        )

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("protected target", result.stderr)
        self.assertFalse(any(call and call[0] == "apply" for call in self.calls()))

    def test_allows_apply_after_enum_global_flag(self) -> None:
        result = self.run_shim(
            "--color",
            "auto",
            "--source",
            str(self.linked),
            "apply",
            "--progress",
            str(self.target),
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        apply_calls = [call for call in self.calls() if "apply" in call]
        self.assertEqual(
            apply_calls,
            [
                [
                    "--color",
                    "auto",
                    "--source",
                    str(self.linked),
                    "apply",
                    "--progress",
                    str(self.target),
                ]
            ],
        )

    def test_refuses_multiple_targets_with_protected_one(self) -> None:
        self.assert_run(
            git(
                self.main,
                "update-index",
                "--skip-worktree",
                "--",
                "home/dot_config/app/config",
            )
        )
        other_target = self.root / "home" / ".config" / "app" / "other"
        mapping = json.dumps(
            {
                str(self.target): "home/dot_config/app/config",
                str(other_target): "home/dot_config/app/other",
            }
        )

        result = self.run_shim(
            "--source",
            str(self.linked),
            "apply",
            str(other_target),
            str(self.target),
            env={"FAKE_SOURCE_MAP": mapping},
        )

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("protected target", result.stderr)
        self.assertFalse(any(call and call[0] == "apply" for call in self.calls()))

    def test_refuses_dirty_main_source(self) -> None:
        source = self.main / "home" / "dot_config" / "app" / "config"
        source.write_text("dirty\n")

        result = self.run_shim("--source", str(self.linked), "apply", str(self.target))

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("local changes", result.stderr)
        self.assertFalse(any(call and call[0] == "apply" for call in self.calls()))

    def test_refuses_staged_main_change(self) -> None:
        source = self.main / "home" / "dot_config" / "app" / "config"
        source.write_text("staged\n")
        self.assert_run(git(self.main, "add", source))

        result = self.run_shim("--source", str(self.linked), "apply", str(self.target))

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("local changes", result.stderr)
        self.assertFalse(any(call and call[0] == "apply" for call in self.calls()))

    def test_allows_explicit_target_apply(self) -> None:
        result = self.run_shim(
            "--source", str(self.linked), "apply", str(self.target), "--force"
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        apply_calls = [call for call in self.calls() if "apply" in call]
        self.assertEqual(
            apply_calls,
            [
                [
                    "--source",
                    str(self.linked),
                    "apply",
                    str(self.target),
                    "--force",
                ]
            ],
        )

    def test_allows_apply_from_main_worktree(self) -> None:
        result = self.run_shim("--source", str(self.main), "apply", str(self.target))

        self.assertEqual(result.returncode, 0, result.stderr)
        apply_calls = [call for call in self.calls() if "apply" in call]
        self.assertEqual(
            apply_calls,
            [["--source", str(self.main), "apply", str(self.target)]],
        )


if __name__ == "__main__":
    unittest.main()
