# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for fish oh-my-posh execution-time exclusions."""

from __future__ import annotations

import os
import shlex
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
CONF_DIR = REPO_ROOT / "home" / "dot_config" / "private_fish" / "conf.d"
FISH = shutil.which("fish")


def run_fish(script: str, stub_script: str | None = None) -> list[str]:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        bin_dir = root / "bin"
        bin_dir.mkdir()
        stub = bin_dir / "oh-my-posh"
        stub.write_text(
            stub_script
            if stub_script is not None
            else (
                "#!/bin/sh\n"
                "printf 'function fish_prompt; echo \"DUR=$CMD_DURATION\"; end\\n'\n"
            ),
            encoding="utf-8",
        )
        stub.chmod(0o755)
        script_path = root / "check.fish"
        script_path.write_text(script, encoding="utf-8")
        env = {
            **os.environ,
            "HOME": str(root),
            "XDG_CONFIG_HOME": str(root / "xdg" / "config"),
            "XDG_DATA_HOME": str(root / "xdg" / "data"),
            "XDG_STATE_HOME": str(root / "xdg" / "state"),
            "TERM": "dumb",
            "PATH": f"{bin_dir}:{os.environ['PATH']}",
        }
        result = subprocess.run(
            [
                FISH,
                "--no-config",
                "--features=no-query-term",
                "-i",
                "-c",
                f"source {shlex.quote(str(script_path))}",
            ],
            check=True,
            capture_output=True,
            encoding="utf-8",
            env=env,
            text=True,
        )
        return result.stdout.splitlines()


@unittest.skipUnless(FISH, "fish is required")
class FishOmpExcludeTests(unittest.TestCase):
    def test_skips_interactive_commands_and_git_subcommands(self) -> None:
        omp = shlex.quote(str(CONF_DIR / "01-omp.fish"))
        script = f"""\
source {omp}
for cmd in 'nvim foo' 'sudo nvim' '/usr/bin/yazi' 'yy' 'git log' \
'git -C repo diff' 'git --no-pager commit' 'git rebase -i main' 'git add -p' \
'sleep 2' 'git push origin log' 'bash -c nvim'
    if __fr_omp_skip_execution_time "$cmd"
        echo "skip:$cmd"
    else
        echo "keep:$cmd"
    end
end
set -g CMD_DURATION 2500
set -g __fr_omp_last_command 'nvim foo'
fish_prompt
echo "restored:$CMD_DURATION"
set -g __fr_omp_last_command 'sleep 2'
fish_prompt
echo "restored:$CMD_DURATION"
"""
        self.assertEqual(
            run_fish(script),
            [
                "skip:nvim foo",
                "skip:sudo nvim",
                "skip:/usr/bin/yazi",
                "skip:yy",
                "skip:git log",
                "skip:git -C repo diff",
                "skip:git --no-pager commit",
                "skip:git rebase -i main",
                "skip:git add -p",
                "keep:sleep 2",
                "keep:git push origin log",
                "keep:bash -c nvim",
                "DUR=0",
                "restored:2500",
                "DUR=2500",
                "restored:2500",
            ],
        )

    def test_reload_refreshes_wrapped_prompt(self) -> None:
        omp = shlex.quote(str(CONF_DIR / "01-omp.fish"))
        stub = """#!/bin/sh
printf 'function fish_prompt; echo "%s $CMD_DURATION"; end\\n' "$STUB_PROMPT"
"""
        script = f"""\
set -gx STUB_PROMPT one
source {omp}
set -gx STUB_PROMPT two
source {omp}
set -g CMD_DURATION 2500
fish_prompt
echo "restored:$CMD_DURATION"
"""
        self.assertEqual(run_fish(script, stub), ["two 2500", "restored:2500"])

    def test_done_reuses_interactive_exclusions(self) -> None:
        omp = shlex.quote(str(CONF_DIR / "01-omp.fish"))
        done = shlex.quote(str(CONF_DIR / "30-done.fish"))
        script = f"""\
source {omp}
source {done}
function __done_matches
    for pattern in $__done_exclude
        if string match -qr -- $pattern $argv[1]
            return 0
        end
    end
    return 1
end
for cmd in 'nvim foo' 'nvimfoo' 'sudo nvim' 'yy' 'git commit' \
'sudo git status' '/usr/bin/git status' 'git push origin main' 'git pull' \
'git fetch' 'sleep 2'
    if __done_matches "$cmd"
        echo "skip:$cmd"
    else
        echo "keep:$cmd"
    end
end
"""
        self.assertEqual(
            run_fish(script),
            [
                "skip:nvim foo",
                "keep:nvimfoo",
                "skip:sudo nvim",
                "skip:yy",
                "skip:git commit",
                "skip:sudo git status",
                "skip:/usr/bin/git status",
                "keep:git push origin main",
                "keep:git pull",
                "keep:git fetch",
                "keep:sleep 2",
            ],
        )


if __name__ == "__main__":
    unittest.main()
