# SPDX-License-Identifier: AGPL-3.0-only
"""Tests for snapshot_suites.py. Run: python3 -m unittest discover -s .github/scripts"""

import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import snapshot_suites  # noqa: E402

ROOT = HERE.parent.parent


def plan(skipped):
    """A Unit plan whose targets skip the given suites, as {target: [suite, …]}."""
    return {
        "testTargets": [
            {"target": {"name": target}, "skippedTests": {"suites": [{"name": s} for s in suites]}}
            for target, suites in skipped.items()
        ]
    }


FIXTURE = plan({
    "ForgeTests": ["OverhaulCreateSnapshotTests", "HelpPageSnapshotTests", "LicencesSnapshotTests",
                   "TabBarSnapshotTests"],
    "GalleryTests": ["GalleryRenderTests", "GallerySnapshotTests", "RunnerControlSnapshotTests"],
})


class SuitesTests(unittest.TestCase):
    def test_lists_every_skipped_suite_as_target_and_suite(self):
        self.assertEqual(snapshot_suites.suites(FIXTURE), [
            "ForgeTests/OverhaulCreateSnapshotTests", "ForgeTests/HelpPageSnapshotTests",
            "ForgeTests/LicencesSnapshotTests", "ForgeTests/TabBarSnapshotTests",
            "GalleryTests/GalleryRenderTests", "GalleryTests/GallerySnapshotTests",
            "GalleryTests/RunnerControlSnapshotTests",
        ])

    def test_a_plan_that_skips_nothing_is_an_error(self):
        with self.assertRaises(snapshot_suites.PlanError):
            snapshot_suites.suites({"testTargets": [{"target": {"name": "ForgeTests"}}]})

    def test_the_repos_unit_plan_lists_the_snapshot_suites(self):
        found = snapshot_suites.suites(json.loads((ROOT / "Unit.xctestplan").read_text()))
        self.assertIn("ForgeTests/OverhaulCreateSnapshotTests", found)
        self.assertIn("GalleryTests/GallerySnapshotTests", found)


class TouchedTests(unittest.TestCase):
    def touched(self, *files):
        return snapshot_suites.touched(snapshot_suites.suites(FIXTURE), list(files))

    def test_a_screens_folder_touches_its_suite(self):
        self.assertEqual(self.touched("App/Sources/Create/CreateHome.swift"),
                         ["ForgeTests/OverhaulCreateSnapshotTests"])

    def test_a_folder_named_by_the_start_of_the_suite(self):
        self.assertEqual(self.touched("App/Sources/Help/HelpView.swift"),
                         ["ForgeTests/HelpPageSnapshotTests"])

    def test_a_file_named_for_the_suite(self):
        self.assertEqual(self.touched("App/Sources/Shared/TabBarItems.swift"),
                         ["ForgeTests/TabBarSnapshotTests"])

    def test_the_suites_own_test_file(self):
        self.assertEqual(self.touched("App/Tests/TabBarSnapshotTests.swift"),
                         ["ForgeTests/TabBarSnapshotTests"])

    def test_a_reference_picture(self):
        self.assertEqual(self.touched("App/Tests/Snapshots/overhaul-create-home-compact.png"),
                         ["ForgeTests/OverhaulCreateSnapshotTests"])

    def test_licences_and_licenses_are_one_word(self):
        self.assertEqual(self.touched("App/Tests/Snapshots/licenses-top-compact.png"),
                         ["ForgeTests/LicencesSnapshotTests"])

    def test_the_gallerys_sources_touch_its_render_suite(self):
        self.assertEqual(self.touched("Gallery/Sources/Entries/Buttons.swift"),
                         ["GalleryTests/GalleryRenderTests"])

    def test_a_suite_folder_in_the_gallerys_tests(self):
        self.assertEqual(self.touched("Gallery/Tests/RunnerControl/Snapshots/a.png"),
                         ["GalleryTests/RunnerControlSnapshotTests"])

    def test_shared_files_touch_no_suite_in_particular(self):
        self.assertEqual(self.touched("Packages/ForgeUI/Sources/ForgeUI/Kit/Card.swift",
                                      "TestSupport/Snapshot.swift", "Forge.xctestplan"), [])

    def test_the_order_is_the_plans_and_each_suite_once(self):
        self.assertEqual(self.touched("App/Tests/TabBarSnapshotTests.swift", "App/Sources/Create/A.swift",
                                      "App/Sources/Create/B.swift"),
                         ["ForgeTests/OverhaulCreateSnapshotTests", "ForgeTests/TabBarSnapshotTests"])


class CommandLineTests(unittest.TestCase):
    def run_script(self, *args, stdin=""):
        return subprocess.run([sys.executable, "-I", str(HERE / "snapshot_suites.py"), *args],
                              input=stdin, capture_output=True, text=True)

    def test_suites_prints_one_per_line(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "Unit.xctestplan")
            pathlib.Path(path).write_text(json.dumps(FIXTURE))
            result = self.run_script("suites", "--plan", path)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines()[0], "ForgeTests/OverhaulCreateSnapshotTests")

    def test_touched_reads_the_files_from_stdin(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "Unit.xctestplan")
            pathlib.Path(path).write_text(json.dumps(FIXTURE))
            result = self.run_script("touched", "--plan", path, stdin="App/Sources/Help/HelpView.swift\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "ForgeTests/HelpPageSnapshotTests\n")

    def test_a_missing_plan_fails_loudly(self):
        result = self.run_script("suites", "--plan", "/nonexistent/Unit.xctestplan")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Unit.xctestplan", result.stderr)


if __name__ == "__main__":
    unittest.main()
