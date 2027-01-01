# SPDX-FileCopyrightText: 2024-2027 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for game name resolution and workspace slug generation."""

import importlib.machinery
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_config" / "hypr" / "scripts" / "game" / "names.py"
loader = importlib.machinery.SourceFileLoader("game_names", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
games = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = games
loader.exec_module(games)


def write_desktop(directory: Path, filename: str, content: str) -> None:
    (directory / filename).write_text(content, encoding="utf-8")


class SlugTests(unittest.TestCase):
    def test_slugifies_title(self) -> None:
        self.assertEqual(
            games.slugify_game_name("  War Thunder  ", "fallback"),
            "war-thunder",
        )
        self.assertEqual(
            games.slugify_game_name("Disco Elysium: The Final Cut", "fallback"),
            "disco-elysium-the-final-cut",
        )
        self.assertEqual(games.slugify_game_name("???", "game-1"), "game-1")


class NameResolverTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        self.apps = root / "applications"
        self.manifests = root / "steamapps"
        self.apps.mkdir()
        self.manifests.mkdir()
        write_desktop(
            self.apps,
            "War Thunder.desktop",
            "[Desktop Entry]\nName=War Thunder\nExec=steam steam://rungameid/236390\n",
        )
        write_desktop(
            self.apps,
            "Disco Elysium.desktop",
            "[Desktop Entry]\nName=Disco Elysium\n"
            "Exec=steam steam://rungameid/632470\n",
        )
        write_desktop(
            self.apps,
            "Sakura Succubus.desktop",
            "[Desktop Entry]\nName=Sakura Succubus\n"
            "Exec=/usr/bin/faugus-launcher --game sakura-succubus\n",
        )
        write_desktop(
            self.apps,
            "Same One.desktop",
            "[Desktop Entry]\nName=Same Game\nExec=steam steam://rungameid/111\n",
        )
        write_desktop(
            self.apps,
            "Same Two.desktop",
            "[Desktop Entry]\nName=Same Game\nExec=steam steam://rungameid/222\n",
        )
        (self.manifests / "appmanifest_457140.acf").write_text(
            'AppState\n{\n\t"appid"\t\t"457140"\n'
            '\t"name"\t\t"Oxygen Not Included"\n}\n',
            encoding="utf-8",
        )

    def resolver(self) -> games.GameNameResolver:
        return games.GameNameResolver(
            app_dirs=[str(self.apps)],
            manifest_dirs=[str(self.manifests)],
        )

    def test_resolves_steam_desktop_and_manifest_names(self) -> None:
        resolver = self.resolver()
        self.assertEqual(
            resolver.workspace_for((100, 1), ("steam", "236390"), None, None),
            "war-thunder",
        )
        self.assertEqual(
            resolver.workspace_for((101, 1), ("steam", "632470"), None, None),
            "disco-elysium",
        )
        self.assertEqual(
            resolver.workspace_for((102, 1), ("steam", "457140"), None, None),
            "oxygen-not-included",
        )

    def test_resolves_faugus_name(self) -> None:
        resolver = self.resolver()
        self.assertEqual(
            resolver.workspace_for((100, 1), ("faugus", "sakura-succubus"), None, None),
            "sakura-succubus",
        )

    def test_falls_back_to_title_and_skips_loading(self) -> None:
        resolver = self.resolver()
        self.assertEqual(
            resolver.workspace_for((100, 1), ("steam", "999"), "  My Game  ", None),
            "my-game",
        )
        self.assertEqual(
            resolver.workspace_for(
                (101, 1), ("steam", "999"), "Loading...", "Other Game"
            ),
            "other-game",
        )
        self.assertEqual(
            resolver.workspace_for((102, 1), ("steam", "999"), "Loading...", ""),
            "game-102",
        )

    def test_group_name_is_cached_and_same_game_shares_workspace(self) -> None:
        resolver = self.resolver()
        first = resolver.workspace_for((100, 1), ("steam", "236390"), None, None)
        second = resolver.workspace_for(
            (100, 1), ("steam", "236390"), "Loading...", None
        )
        other_launch = resolver.workspace_for((101, 2), ("steam", "236390"), None, None)
        self.assertEqual(first, "war-thunder")
        self.assertEqual(second, "war-thunder")
        self.assertEqual(other_launch, "war-thunder")

    def test_colliding_names_get_unique_suffixes(self) -> None:
        resolver = self.resolver()
        first = resolver.workspace_for((100, 1), ("steam", "111"), None, None)
        second = resolver.workspace_for((101, 1), ("steam", "222"), None, None)
        self.assertEqual(first, "same-game")
        self.assertEqual(second, "same-game-222")


if __name__ == "__main__":
    unittest.main()
