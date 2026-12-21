# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Regression tests for the generated-file checker."""

import importlib.util
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "check-generated.py"
spec = importlib.util.spec_from_file_location("check_generated", SCRIPT)
check_generated = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check_generated)


class ParseGeneratedTests(unittest.TestCase):
    def test_parses_only_true_attributes(self) -> None:
        output = (
            "a.toml\0linguist-generated\0true\0"
            "b.el\0linguist-generated\0false\0"
            "c.el\0linguist-generated\0unspecified\0"
        )
        self.assertEqual(check_generated.parse_generated_paths(output), ["a.toml"])


class BannerTests(unittest.TestCase):
    def test_finds_hash_banner(self) -> None:
        lines = ["# Generated from docs/tooling.org - do not edit directly.", ""]
        self.assertEqual(
            check_generated.find_banner(lines),
            (0, "docs/tooling.org"),
        )

    def test_finds_elisp_banner(self) -> None:
        lines = [
            ";;; config.el -*- lexical-binding: t; -*-",
            ";; Generated from config.org - do not edit directly.",
        ]
        self.assertEqual(
            check_generated.find_banner(lines),
            (1, "config.org"),
        )

    def test_rejects_banner_after_window(self) -> None:
        lines = ["x"] * 12 + ["// Generated from config.org - do not edit directly."]
        self.assertIsNone(check_generated.find_banner(lines))


class SourceResolutionTests(unittest.TestCase):
    def test_resolves_source_in_parent_directory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "doom").mkdir()
            source = root / "doom" / "config.org"
            source.write_text("* x\n", encoding="utf-8")
            target = root / "doom" / "config" / "fr-startup.el"
            target.parent.mkdir()
            self.assertEqual(
                check_generated.resolve_source(root, target, "config.org"),
                source,
            )

    def test_resolves_source_from_repo_root(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "docs").mkdir()
            source = root / "docs" / "externals.org"
            source.write_text("* x\n", encoding="utf-8")
            target = root / "home" / "externals.toml.tmpl"
            target.parent.mkdir(parents=True)
            self.assertEqual(
                check_generated.resolve_source(root, target, "docs/externals.org"),
                source,
            )

    def test_rejects_missing_source(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            target = root / "generated.el"
            self.assertIsNone(
                check_generated.resolve_source(root, target, "missing.org")
            )


class GeneratedFileTests(unittest.TestCase):
    def make_file(self, root: Path, text: str) -> Path:
        source = root / "config.org"
        source.write_text("* x\n", encoding="utf-8")
        target = root / "config.el"
        target.write_text(text, encoding="utf-8")
        return target

    def test_valid_generated_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.make_file(
                root,
                ";;; config.el -*- lexical-binding: t; -*-\n"
                ";; Generated from config.org - do not edit directly.\n"
                "\n"
                "(setq x 1)\n",
            )
            self.assertEqual(
                check_generated.check_generated_file(root, "config.el", set()),
                [],
            )

    def test_blank_line_before_banner_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.make_file(
                root,
                ";;; config.el -*- lexical-binding: t; -*-\n"
                "\n"
                ";; Generated from config.org - do not edit directly.\n"
                "\n",
            )
            errors = check_generated.check_generated_file(root, "config.el", set())
            self.assertTrue(any("blank line before" in error for error in errors))

    def test_banner_must_be_followed_by_blank_line(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.make_file(
                root,
                ";;; config.el -*- lexical-binding: t; -*-\n"
                ";; Generated from config.org - do not edit directly.\n"
                "(setq x 1)\n",
            )
            errors = check_generated.check_generated_file(root, "config.el", set())
            self.assertTrue(
                any("followed by a blank line" in error for error in errors)
            )

    def test_missing_banner_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.make_file(root, ";;; config.el -*- lexical-binding: t; -*-\n")
            errors = check_generated.check_generated_file(root, "config.el", set())
            self.assertTrue(any("missing" in error for error in errors))

    def test_missing_source_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            target = root / "dir" / "generated.el"
            target.parent.mkdir()
            target.write_text(
                ";; Generated from missing.org - do not edit directly.\n\n(setq x 1)\n",
                encoding="utf-8",
            )
            errors = check_generated.check_generated_file(
                root, "dir/generated.el", set()
            )
            self.assertTrue(any("source does not exist" in error for error in errors))

    def test_visible_generated_file_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.make_file(
                root,
                ";; Generated from config.org - do not edit directly.\n\n",
            )
            errors = check_generated.check_generated_file(
                root, "config.el", {"config.el"}
            )
            self.assertTrue(any("not ignored" in error for error in errors))


class ElispHeaderTests(unittest.TestCase):
    def test_accepts_relative_module_path(self) -> None:
        self.assertEqual(
            check_generated.check_elisp_header(
                "home/dot_config/doom/modules/tools/x/config.el",
                ";;; tools/x/config.el -*- lexical-binding: t; -*-\n",
            ),
            [],
        )

    def test_accepts_description(self) -> None:
        self.assertEqual(
            check_generated.check_elisp_header(
                "home/dot_config/doom/modules/tools/x/test/x-test.el",
                ";;; tools/x/test/x-test.el --- Tests for x -*- lexical-binding: t; -*-\n",
            ),
            [],
        )

    def test_accepts_packages_no_byte_compile(self) -> None:
        self.assertEqual(
            check_generated.check_elisp_header(
                "home/dot_config/doom/packages.el",
                ";;; packages.el -*- no-byte-compile: t; -*-\n",
            ),
            [],
        )

    def test_rejects_mismatched_path(self) -> None:
        errors = check_generated.check_elisp_header(
            "home/dot_config/doom/config.el",
            ";;; wrong.el -*- lexical-binding: t; -*-\n",
        )
        self.assertTrue(any("does not match" in error for error in errors))

    def test_rejects_missing_cookie(self) -> None:
        errors = check_generated.check_elisp_header(
            "home/dot_config/doom/config.el",
            ";;; config.el -*-\n",
        )
        self.assertTrue(any("missing" in error for error in errors))

    def test_rejects_basename_for_module_path(self) -> None:
        errors = check_generated.check_elisp_header(
            "home/dot_config/doom/modules/tools/x/config.el",
            ";;; config.el -*- lexical-binding: t; -*-\n",
        )
        self.assertTrue(any("does not match" in error for error in errors))


if __name__ == "__main__":
    unittest.main()
