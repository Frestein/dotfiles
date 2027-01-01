# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the Lua/LuaJIT project version helper."""

from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
HELPER = REPO_ROOT / "home" / "dot_local" / "bin" / "executable_lua-project-version"


@unittest.skipUnless(
    shutil.which("lua") and shutil.which("luajit"),
    "lua and luajit are required",
)
class LuaProjectVersionTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)

    def tearDown(self) -> None:
        self.temp.cleanup()

    def version(self, project: Path) -> str:
        result = subprocess.run(
            [str(HELPER)],
            cwd=project,
            check=True,
            capture_output=True,
            encoding="utf-8",
            env={**os.environ, "HOME": str(self.root)},
            text=True,
        )
        return result.stdout.strip()

    def test_luarc_runtime(self) -> None:
        luajit = self.root / "luajit-project"
        luajit.mkdir()
        (luajit / ".luarc.json").write_text(
            '{\n  "runtime.version": "LuaJIT"\n}\n',
            encoding="utf-8",
        )
        self.assertRegex(self.version(luajit), r"^LuaJIT \d+\.\d+$")

        lua = self.root / "lua-project"
        lua.mkdir()
        (lua / ".luarc.json").write_text(
            '{\n  "runtime.version": "Lua 5.5"\n}\n',
            encoding="utf-8",
        )
        self.assertRegex(self.version(lua), r"^Lua 5\.5\.\d+$")

    @unittest.skipUnless(shutil.which("lua5.4"), "lua5.4 is required")
    def test_luarc_lua54_runtime(self) -> None:
        project = self.root / "lua54-project"
        project.mkdir()
        (project / ".luarc.json").write_text(
            '{\n  "runtime.version": "Lua 5.4"\n}\n',
            encoding="utf-8",
        )
        self.assertRegex(self.version(project), r"^Lua 5\.4\.\d+$")

    @unittest.skipUnless(shutil.which("lua5.1"), "lua5.1 is required")
    def test_luarc_lua51_runtime(self) -> None:
        project = self.root / "lua51-project"
        project.mkdir()
        (project / ".luarc.json").write_text(
            '{\n  "runtime.version": "Lua 5.1"\n}\n',
            encoding="utf-8",
        )
        self.assertRegex(self.version(project), r"^Lua 5\.1\.\d+$")

    def test_luajit_marker_and_nested_directory(self) -> None:
        project = self.root / "marked"
        nested = project / "src" / "nested"
        nested.mkdir(parents=True)
        (project / ".luajit").write_text("\n", encoding="utf-8")
        self.assertRegex(self.version(nested), r"^LuaJIT \d+\.\d+$")

    def test_vim_yml_lua51_base(self) -> None:
        project = self.root / "nvim"
        project.mkdir()
        (project / "vim.yml").write_text(
            "base: lua51\nname: vim\n",
            encoding="utf-8",
        )
        self.assertRegex(self.version(project), r"^LuaJIT \d+\.\d+$")

    def test_fallback_to_lua(self) -> None:
        project = self.root / "plain"
        project.mkdir()
        self.assertRegex(self.version(project), r"^Lua \d+\.\d+\.\d+$")


if __name__ == "__main__":
    unittest.main()
