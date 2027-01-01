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
ESHELL_THEME = (
    REPO_ROOT / "home" / "dot_config" / "oh-my-posh" / "themes" / "eshell.omp.toml"
)
OMP = shutil.which("oh-my-posh")

ICON_WORKING = "\U000f11e8"
ICON_STAGED = "\U000f0e29"
ICON_STASH = "\U000f120e"
ICON_WORKTREE = "\U000f13d2"
ICON_LUA = "\ue620"
ICON_FENNEL = "\ue6af"
ICON_RUST = "\ue7a8"
ICON_NODE = "\ue718"
ICON_DENO = "\ue7c0"
ICON_BUN = "\ue76f"
ICON_PHP = "\ue73d"
ICON_CLOJURE = "\ue768"
ICON_JAVA = "\ue738"
ICON_NIM = "\ue841"
ICON_PERL = "\ue769"
ICON_ZIG = "\ue8ef"
ICON_RUBY = "\ue739"
ICON_HASKELL = "\ue777"
ICON_EMACS = "\ue632"
ICON_COMMON_LISP = "\ue6b0"
ICON_CMAKE = "\ue794"
ICON_DOCKER = "\ue7b0"
ICON_NIX = "\U000f1105"
ICON_PROJECT = "\uf487"


def clean_env(extra: dict[str, str] | None = None) -> dict[str, str]:
    env = {
        key: value
        for key, value in os.environ.items()
        if not key.startswith(("POSH_", "GIT_"))
        and key
        not in (
            "FISH__BIND_MODE",
            "SSH_CONNECTION",
            "SSH_CLIENT",
            "DOCKER_CONTEXT",
            "DOCKER_HOST",
            "DOCKER_CONFIG",
            "IN_NIX_SHELL",
        )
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
    theme: Path = THEME,
) -> str:
    result = subprocess.run(
        [
            OMP,
            "print",
            prompt,
            "--config",
            str(theme),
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
        cwd=cwd,
        text=True,
    )
    return result.stdout


def write_tool(directory: Path, name: str, output: str) -> None:
    directory.mkdir(parents=True, exist_ok=True)
    tool = directory / name
    tool.write_text(f"#!/bin/sh\nprintf '%s\\n' '{output}'\n", encoding="utf-8")
    tool.chmod(0o755)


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

    def test_language_segments(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            bin_dir = root / "bin"
            bin_dir.mkdir()
            helper = (
                REPO_ROOT
                / "home"
                / "dot_local"
                / "bin"
                / "executable_lua-project-version"
            )
            (bin_dir / "lua-project-version").symlink_to(helper)
            base_env = {
                "FISH__BIND_MODE": "insert",
                "PATH": f"{bin_dir}:{os.environ['PATH']}",
            }
            cases = [
                ("lua", "main.lua", ICON_LUA, "Lua "),
                ("luajit", "main.lua", ICON_LUA, "LuaJIT 2.1"),
                ("fennel", "main.fnl", ICON_FENNEL, None),
                ("rust", "Cargo.toml", ICON_RUST, None),
                ("node", "package.json", ICON_NODE, None),
                ("deno", "deno.json", ICON_DENO, None),
                ("bun", "bun.lock", ICON_BUN, None),
                ("php", "index.php", ICON_PHP, None),
                ("clojure", "main.clj", ICON_CLOJURE, None),
                ("nim", "main.nim", ICON_NIM, None),
                ("perl", "main.pl", ICON_PERL, None),
                ("zig", "main.zig", ICON_ZIG, None),
                ("ruby", "main.rb", ICON_RUBY, None),
                ("haskell", "Main.hs", ICON_HASKELL, None),
                ("cmake", "CMakeLists.txt", ICON_CMAKE, None),
            ]
            for name, filename, icon, expected in cases:
                with self.subTest(language=name):
                    project = root / name
                    project.mkdir()
                    (project / filename).write_text("\n", encoding="utf-8")
                    if name == "luajit":
                        (project / ".luajit").write_text("\n", encoding="utf-8")
                    line = run_omp(
                        "primary",
                        shell="fish",
                        cwd=project,
                        env=base_env,
                        width=160,
                    ).splitlines()[0]
                    self.assertIn(icon, line)
                    if expected:
                        self.assertIn(expected, line)
                    if name == "clojure":
                        self.assertNotIn(ICON_JAVA, line)
                    if name == "node":
                        self.assertNotIn(ICON_DENO, line)
                        self.assertNotIn(ICON_BUN, line)
                    if name == "deno":
                        self.assertNotIn(ICON_NODE, line)
                        self.assertNotIn(ICON_BUN, line)
                    if name == "bun":
                        self.assertNotIn(ICON_NODE, line)
                        self.assertNotIn(ICON_DENO, line)

    def test_lisp_language_segments(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base_env = {"FISH__BIND_MODE": "insert"}

            emacsclient_bin = root / "bin-emacsclient"
            write_tool(emacsclient_bin, "emacsclient", "emacsclient 42.1")
            project = root / "emacs-client"
            project.mkdir()
            (project / "init.el").write_text("(provide 'init)\n", encoding="utf-8")
            line = run_omp(
                "primary",
                shell="fish",
                cwd=project,
                env={**base_env, "PATH": str(emacsclient_bin)},
            ).splitlines()[0]
            self.assertIn(f"{ICON_EMACS} 42.1", line)

            emacs_bin = root / "bin-emacs"
            write_tool(emacs_bin, "emacs", "GNU Emacs 43.2")
            line = run_omp(
                "primary",
                shell="fish",
                cwd=project,
                env={**base_env, "PATH": str(emacs_bin)},
            ).splitlines()[0]
            self.assertIn(f"{ICON_EMACS} 43.2", line)

            sbcl_bin = root / "bin-sbcl"
            write_tool(sbcl_bin, "sbcl", "SBCL 2.4.0")
            for extension in ("lisp", "lsp", "asd"):
                with self.subTest(extension=extension):
                    project = root / f"common-lisp-{extension}"
                    project.mkdir()
                    (project / f"demo.{extension}").write_text(
                        "(defpackage :demo)\n", encoding="utf-8"
                    )
                    line = run_omp(
                        "primary",
                        shell="fish",
                        cwd=project,
                        env={**base_env, "PATH": str(sbcl_bin)},
                    ).splitlines()[0]
                    self.assertIn(f"{ICON_COMMON_LISP} 2.4.0", line)

            empty_bin = root / "bin-empty"
            empty_bin.mkdir()
            missing = root / "common-lisp-missing"
            missing.mkdir()
            (missing / "demo.lisp").write_text("(defpackage :demo)\n", encoding="utf-8")
            line = run_omp(
                "primary",
                shell="fish",
                cwd=missing,
                env={**base_env, "PATH": str(empty_bin)},
            ).splitlines()[0]
            self.assertIn(f"{ICON_COMMON_LISP} ?", line)
            self.assertNotIn("NO VERSION", line)

    def test_project_segment_follows_language(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory)
            (project / "Cargo.toml").write_text(
                '[package]\nname = "demo"\nversion = "0.1.0"\n',
                encoding="utf-8",
            )
            line = run_omp(
                "primary",
                shell="fish",
                cwd=project,
                env={"FISH__BIND_MODE": "insert"},
                width=120,
            ).splitlines()[0]
            self.assertIn(f"{ICON_PROJECT} 0.1.0 demo", line)
            self.assertLess(line.index(ICON_RUST), line.index(ICON_PROJECT))

    def test_letter_path_style(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory) / "home"
            project = (
                home / ".local" / "share" / "chezmoi" / "home" / "dot_config" / "nvim"
            )
            project.mkdir(parents=True)
            line = run_omp(
                "primary",
                shell="fish",
                cwd=project,
                env={"FISH__BIND_MODE": "insert", "HOME": str(home)},
                width=120,
            ).splitlines()[0]
            self.assertIn("~/.l/s/c/h/d/nvim", line)

    def test_eshell_theme_language_and_path(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            home = root / "home"
            project = (
                home / ".local" / "share" / "chezmoi" / "home" / "dot_config" / "nvim"
            )
            project.mkdir(parents=True)
            bin_dir = root / "bin"
            bin_dir.mkdir()
            helper = (
                REPO_ROOT
                / "home"
                / "dot_local"
                / "bin"
                / "executable_lua-project-version"
            )
            (bin_dir / "lua-project-version").symlink_to(helper)
            write_tool(bin_dir, "emacsclient", "emacsclient 42.1")
            write_tool(bin_dir, "sbcl", "SBCL 2.4.0")
            (project / "main.lua").write_text("print(1)\n", encoding="utf-8")
            (project / ".luajit").write_text("\n", encoding="utf-8")
            (project / "main.fnl").write_text("(print 1)\n", encoding="utf-8")
            (project / "init.el").write_text("(provide 'init)\n", encoding="utf-8")
            (project / "demo.lisp").write_text("(defpackage :demo)\n", encoding="utf-8")
            (project / "Cargo.toml").write_text(
                '[package]\nname = "x"\nversion = "0.1.0"\n', encoding="utf-8"
            )
            output = run_omp(
                "primary",
                shell="eshell",
                cwd=project,
                env={
                    "FISH__BIND_MODE": "insert",
                    "HOME": str(home),
                    "PATH": f"{bin_dir}:{os.environ['PATH']}",
                    "POSH_VI_MODE": "I",
                },
                width=160,
                theme=ESHELL_THEME,
            )
            self.assertIn("~/.l/s/c/h/d/nvim", output)
            self.assertIn(f"{ICON_LUA} LuaJIT 2.1", output)
            self.assertIn(ICON_FENNEL, output)
            self.assertIn(f"{ICON_EMACS} 42.1", output)
            self.assertIn(f"{ICON_COMMON_LISP} 2.4.0", output)
            self.assertNotIn("]  [", output.splitlines()[0])
            self.assertIn(ICON_RUST, output)
            self.assertIn(f"{ICON_PROJECT} 0.1.0 x", output)
            self.assertLess(output.index(ICON_RUST), output.index(ICON_PROJECT))
            self.assertLess(output.index(ICON_EMACS), output.index(ICON_PROJECT))
            self.assertLess(output.index(ICON_COMMON_LISP), output.index(ICON_PROJECT))
            self.assertIn("[I]", output)

    def test_context_segments(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            line = run_omp(
                "primary",
                shell="fish",
                cwd=directory,
                env={
                    "FISH__BIND_MODE": "insert",
                    "DOCKER_CONTEXT": "demo",
                    "IN_NIX_SHELL": "pure",
                },
                width=160,
            ).splitlines()[0]
            self.assertIn(f"{ICON_DOCKER} demo", line)
            self.assertIn(f"{ICON_NIX} nix-pure shell", line)


if __name__ == "__main__":
    unittest.main()
