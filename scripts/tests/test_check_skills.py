# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Regression tests for the skill checker."""

import importlib.util
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "check-skills.py"
spec = importlib.util.spec_from_file_location("check_skills", SCRIPT)
check_skills = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check_skills)


class SkillCheckTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tempdir = tempfile.TemporaryDirectory()
        self.root = Path(self.tempdir.name)

    def tearDown(self) -> None:
        self.tempdir.cleanup()

    def write(self, relative: str, text: str) -> Path:
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def test_valid_frontmatter(self) -> None:
        path = self.write(
            "demo/SKILL.md",
            "---\nname: Demo\ndescription: A demo skill.\n---\n",
        )
        self.assertEqual(check_skills.check_frontmatter(path), [])

    def test_display_name_may_differ_from_directory(self) -> None:
        path = self.write(
            "commit/SKILL.md",
            "---\nname: Commit message\ndescription: A demo skill.\n---\n",
        )
        self.assertEqual(check_skills.check_frontmatter(path), [])

    def test_missing_description_is_reported(self) -> None:
        path = self.write("demo/SKILL.md", "---\nname: Demo\n---\n")
        self.assertEqual(
            check_skills.check_frontmatter(path),
            [f"{path}: missing or empty description"],
        )

    def test_missing_frontmatter_is_reported(self) -> None:
        path = self.write("demo/SKILL.md", "# Demo\n")
        self.assertEqual(
            check_skills.check_frontmatter(path),
            [f"{path}: missing YAML frontmatter"],
        )

    def test_invalid_yaml_is_reported(self) -> None:
        path = self.write(
            "demo/SKILL.md",
            "---\ndescription: [unclosed\n---\n",
        )
        self.assertIn(
            "invalid YAML frontmatter",
            check_skills.check_frontmatter(path)[0],
        )

    def test_invalid_id_is_rejected(self) -> None:
        self.assertFalse(check_skills.ID_PATTERN.fullmatch("Bad_ID"))
        self.assertTrue(check_skills.ID_PATTERN.fullmatch("good-id-2"))

    def test_duplicate_ids_are_reported(self) -> None:
        first = self.root / "first"
        second = self.root / "second"
        self.write("first/demo/SKILL.md", "---\ndescription: First.\n---\n")
        self.write("second/demo/SKILL.md", "---\ndescription: Second.\n---\n")
        errors = check_skills.check_duplicate_ids((first, second))
        self.assertEqual(len(errors), 1)
        self.assertIn("duplicate skill ID 'demo'", errors[0])

    def test_local_links_are_checked(self) -> None:
        self.write("demo/references/existing.md", "# Existing\n")
        path = self.write(
            "demo/SKILL.md",
            "---\ndescription: Links.\n---\n"
            "[ok](references/existing.md)\n"
            "[broken](references/missing.md)\n"
            "[web](https://example.com)\n"
            "[anchor](#section)\n"
            "[target](~/.config/example)\n",
        )
        self.assertEqual(
            check_skills.check_links(path),
            [f"{path}: broken local link: references/missing.md"],
        )

    def test_skill_identity_for_nested_file(self) -> None:
        root = self.root / "skills"
        path = self.write("skills/demo/references/topic.md", "# Topic\n")
        self.assertEqual(
            check_skills.skill_identity(path, (root,)),
            ("demo", root / "demo"),
        )

    def test_entry_files_include_flat_and_directory_skills(self) -> None:
        root = self.root / "skills"
        self.write("skills/demo/SKILL.md", "---\ndescription: Demo.\n---\n")
        self.write("skills/flat.md", "---\ndescription: Flat.\n---\n")
        self.assertEqual(
            [path.name for path in check_skills.entry_files((root,))],
            ["SKILL.md", "flat.md"],
        )


if __name__ == "__main__":
    unittest.main()
