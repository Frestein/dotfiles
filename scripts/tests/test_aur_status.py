# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the AUR status helper."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import sys
import unittest
from importlib.machinery import SourceFileLoader
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "home" / "dot_local" / "bin" / "executable_aur-status"
loader = SourceFileLoader("aur_status", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
if spec is None:
    raise RuntimeError(f"Cannot load {SCRIPT}")
aur_status = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = aur_status
spec.loader.exec_module(aur_status)


class AurStatusTests(unittest.TestCase):
    def test_build_aur_statuses_stores_co_maintainers(self) -> None:
        results = {
            "pkg": {
                "Name": "pkg",
                "Maintainer": "Frestein",
                "CoMaintainers": ["Other", "CoUser"],
            }
        }
        packages = aur_status.build_aur_statuses({"pkg": "1.0"}, results)
        self.assertEqual(packages[0].co_maintainers, ("Other", "CoUser"))

    def test_relation_markers(self) -> None:
        with mock.patch.object(aur_status, "AUR_USER", "Frestein"):
            personal = aur_status.PackageStatus(
                name="mine", installed="1", maintainer="Frestein"
            )
            co = aur_status.PackageStatus(
                name="shared",
                installed="1",
                maintainer="Other",
                co_maintainers=("frestein",),
            )
            unrelated = aur_status.PackageStatus(
                name="other", installed="1", maintainer="Someone"
            )
        self.assertEqual(aur_status.package_relation(personal), "P")
        self.assertEqual(aur_status.package_relation(co), "C")
        self.assertIsNone(aur_status.package_relation(unrelated))
        self.assertEqual(aur_status.relation_marker(personal, markup=False), "P ")
        self.assertEqual(aur_status.relation_marker(unrelated, markup=False), "  ")

    def test_tooltip_marks_personal_and_co_maintained_packages(self) -> None:
        with mock.patch.object(aur_status, "AUR_USER", "Frestein"):
            packages = [
                aur_status.PackageStatus(
                    name="mine",
                    installed="1",
                    maintainer="Frestein",
                    out_of_date="2026-01-01",
                    statuses=("flagged",),
                ),
                aur_status.PackageStatus(
                    name="shared",
                    installed="1",
                    maintainer="Other",
                    co_maintainers=("Frestein",),
                    statuses=("orphan",),
                ),
                aur_status.PackageStatus(
                    name="other",
                    installed="1",
                    maintainer="Someone",
                    statuses=("missing",),
                ),
            ]
            count, tooltip, package_class = aur_status.build_summary(
                packages, markup=True
            )
        self.assertEqual(count, 3)
        self.assertEqual(package_class, "flagged")
        self.assertIn(
            '<b>AUR</b> <span foreground="#fabd2f">3 packages need attention</span>',
            tooltip,
        )
        self.assertIn(
            '<span foreground="#b8bb26"><b>P</b></span> <b>mine</b>'
            ' <span foreground="#928374">(2026-01-01)</span>',
            tooltip,
        )
        self.assertIn(
            '<span foreground="#83a598"><b>C</b></span> <b>shared</b>'
            ' <span foreground="#928374">(1)</span>',
            tooltip,
        )
        self.assertIn("  <b>other</b>", tooltip)

    def test_json_includes_co_maintainers_and_relation(self) -> None:
        with mock.patch.object(aur_status, "AUR_USER", "Frestein"):
            packages = [
                aur_status.PackageStatus(
                    name="mine", installed="2", maintainer="Frestein"
                )
            ]
            payload = aur_status.json_packages(packages)
        self.assertEqual(
            payload["packages"][0]["co_maintainers"],
            [],
        )
        self.assertEqual(payload["packages"][0]["relation"], "P")

    def test_table_marks_relation_prefix(self) -> None:
        with mock.patch.object(aur_status, "AUR_USER", "Frestein"):
            package = aur_status.PackageStatus(
                name="mine",
                installed="1.0",
                maintainer="Frestein",
                statuses=("flagged",),
            )
            stdout = io.StringIO()
            with contextlib.redirect_stdout(stdout):
                aur_status.print_table([package])
        self.assertIn("P mine", stdout.getvalue())

    def test_waybar_error_tooltip_uses_pango_markup(self) -> None:
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            aur_status.emit_error_waybar()
        payload = json.loads(stdout.getvalue())
        self.assertEqual(payload["text"], "?")
        self.assertEqual(
            payload["tooltip"],
            '<b>AUR</b> <span foreground="#fb4934">'
            "request failed and no cached data</span>",
        )

    def test_waybar_without_issues_keeps_tooltip_and_clean_class(self) -> None:
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            aur_status.print_waybar([], None)
        payload = json.loads(stdout.getvalue())
        self.assertEqual(payload["text"], "")
        self.assertEqual(payload["class"], "clean")
        self.assertEqual(
            payload["tooltip"],
            '<b>AUR</b> <span foreground="#b8bb26">no issues</span>',
        )

    def test_waybar_stale_without_issues_uses_stale_class(self) -> None:
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            aur_status.print_waybar([], 1767225600)
        payload = json.loads(stdout.getvalue())
        self.assertEqual(payload["text"], "")
        self.assertEqual(payload["class"], "stale")
        self.assertIn("Showing cached data from", payload["tooltip"])

    def test_hybrid_includes_flagged_maintained_packages_not_installed(self) -> None:
        results = {
            "installed": {"Name": "installed", "Maintainer": "Other"},
            "mine": {
                "Name": "mine",
                "Maintainer": "Frestein",
                "OutOfDate": 1767225600,
            },
            "foreign": {
                "Name": "foreign",
                "Maintainer": "Other",
                "OutOfDate": 1767225600,
            },
        }
        with mock.patch.object(aur_status, "AUR_USER", "Frestein"):
            packages = aur_status.build_aur_statuses({"installed": "1.0"}, results)
            problems = aur_status.select_packages(packages, False)
            listed = aur_status.select_packages(packages, True)
            payload = aur_status.json_packages(packages)
        by_name = {package.name: package for package in packages}
        self.assertEqual(set(by_name), {"installed", "mine"})
        self.assertIsNone(by_name["mine"].installed)
        self.assertEqual(by_name["mine"].statuses, ("flagged",))
        self.assertEqual([problem.name for problem in problems], ["mine"])
        self.assertEqual([package.name for package in listed], ["mine", "installed"])
        json_packages = {entry["name"]: entry for entry in payload["packages"]}
        self.assertIsNone(json_packages["mine"]["installed"])
        self.assertEqual(json_packages["mine"]["relation"], "P")

    def test_tooltip_marks_flagged_package_not_installed(self) -> None:
        with mock.patch.object(aur_status, "AUR_USER", "Frestein"):
            packages = [
                aur_status.PackageStatus(
                    name="mine",
                    installed=None,
                    maintainer="Frestein",
                    out_of_date="2026-01-01",
                    statuses=("flagged",),
                )
            ]
            count, tooltip, package_class = aur_status.build_summary(
                packages, markup=True
            )
        self.assertEqual(count, 1)
        self.assertEqual(package_class, "flagged")
        self.assertIn(
            '<b>mine</b> <span foreground="#928374">(2026-01-01, not installed)</span>',
            tooltip,
        )

    def test_table_shows_dash_for_uninstalled_package(self) -> None:
        with mock.patch.object(aur_status, "AUR_USER", "Frestein"):
            package = aur_status.PackageStatus(
                name="mine",
                installed=None,
                maintainer="Frestein",
                out_of_date="2026-01-01",
                statuses=("flagged",),
            )
            stdout = io.StringIO()
            with contextlib.redirect_stdout(stdout):
                aur_status.print_table([package])
        output = stdout.getvalue()
        self.assertIn("P mine", output)
        self.assertIn(" - ", output)

    def test_fetch_all_aur_info_merges_maintained_packages(self) -> None:
        installed_info = {
            "installed": {
                "Name": "installed",
                "Maintainer": "Other",
                "CoMaintainers": ["Frestein"],
            }
        }
        maintained_info = {
            "mine": {
                "Name": "mine",
                "Maintainer": "Frestein",
                "OutOfDate": 1767225600,
            },
            "installed": {"Name": "installed", "Maintainer": "Frestein"},
        }
        with (
            mock.patch.object(
                aur_status, "fetch_aur_info", return_value=installed_info
            ),
            mock.patch.object(
                aur_status,
                "fetch_aur_maintained_info",
                return_value=maintained_info,
            ),
        ):
            results = aur_status.fetch_all_aur_info(["installed"])
        self.assertEqual(set(results), {"installed", "mine"})
        self.assertEqual(results["installed"], installed_info["installed"])
        self.assertEqual(results["mine"], maintained_info["mine"])


if __name__ == "__main__":
    unittest.main()
