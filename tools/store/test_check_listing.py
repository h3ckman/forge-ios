# SPDX-License-Identifier: AGPL-3.0-only
"""Tests for check_listing.py's content-rights check: every license the paragraph names is backed by a
row of a third-party.json.

    python3 -m unittest discover -s tools/store
"""
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_listing  # noqa: E402


def row(row_id: str, license_: str, kind: str = "binary", use: str = "shipped") -> dict:
    return {"id": row_id, "license": license_, "kind": kind, "use": use}


LISTS = {
    "forge-ios": [row("qwen", "Apache-2.0", "model", "downloaded"), row("meter", "BSD-3-Clause", "data", "test")],
    "slicerkit": [row("orcacore", "AGPL-3.0-only")],
    "sampo-3d": [row("inter", "OFL-1.1", "font"), row("yellowtail", "Apache-2.0", "font")],
}


def listing(paragraph: str, claims: list[tuple[str, str]]) -> str:
    table = "\n".join(f"| {words} | {rows} |" for words, rows in claims)
    return (f"**Content rights:** **Yes.**\n\n```\n{paragraph}\n```\n\n| Claim | Backed by |\n|---|---|\n{table}\n\n"
            "## Version information\n")


def problems(paragraph: str, *claims: tuple[str, str]) -> list[str]:
    return check_listing.content_rights_problems(listing(paragraph, list(claims)), LISTS)


class ContentRightsTests(unittest.TestCase):
    def test_a_backed_claim_passes(self) -> None:
        self.assertEqual(problems("Profiles come from OrcaSlicer (AGPL-3.0).",
                                  ("OrcaSlicer (AGPL-3.0)", "`slicerkit:orcacore`")), [])

    def test_a_kind_stands_for_all_its_rows(self) -> None:
        self.assertEqual(problems("Fonts, under the SIL Open Font License 1.1 or Apache-2.0.",
                                  ("Fonts, under the SIL Open Font License 1.1 or Apache-2.0", "`sampo-3d:font/*`")), [])

    def test_a_license_the_rows_have_and_the_claim_leaves_out(self) -> None:
        found = problems("Fonts, under the SIL Open Font License 1.1.",
                         ("Fonts, under the SIL Open Font License 1.1", "`sampo-3d:font/*`"))
        self.assertEqual(len(found), 1)
        self.assertIn("Apache-2.0", found[0])

    def test_a_license_no_row_backs(self) -> None:
        found = problems("OrcaSlicer (MIT).", ("OrcaSlicer (MIT)", "`slicerkit:orcacore`"))
        self.assertEqual(len(found), 1)
        self.assertIn("MIT", found[0])

    def test_a_license_outside_every_claim(self) -> None:
        found = problems("OrcaSlicer (AGPL-3.0) and Boost (BSL-1.0).", ("OrcaSlicer (AGPL-3.0)", "`slicerkit:orcacore`"))
        self.assertEqual(len(found), 1)
        self.assertIn("BSL-1.0", found[0])

    def test_a_row_that_is_not_there(self) -> None:
        found = problems("OrcaSlicer (AGPL-3.0).", ("OrcaSlicer (AGPL-3.0)", "`slicerkit:gone`"))
        self.assertTrue(any("slicerkit:gone" in p for p in found), found)

    def test_a_row_that_never_ships_backs_nothing(self) -> None:
        found = problems("Meter (BSD-3-Clause).", ("Meter (BSD-3-Clause)", "`forge-ios:meter`"))
        self.assertTrue(any("forge-ios:meter" in p for p in found), found)

    def test_a_claim_the_paragraph_no_longer_makes(self) -> None:
        found = problems("Nothing here.", ("OrcaSlicer (AGPL-3.0)", "`slicerkit:orcacore`"))
        self.assertEqual(len(found), 1)

    def test_our_own_content_needs_no_row(self) -> None:
        self.assertEqual(problems("Originals (CC BY-NC-SA 4.0).", ("Originals (CC BY-NC-SA 4.0)", "our own")), [])

    def test_no_table_fails(self) -> None:
        self.assertTrue(check_listing.content_rights_problems("**Content rights:** **Yes.**\n\n```\nMIT\n```\n", LISTS))


class ListsTests(unittest.TestCase):
    """The included repos' lists come from checkouts at the pinned revision, never from another."""

    def setUp(self) -> None:
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.root = Path(self.folder.name)
        self.checkouts = self.root / ".build/dd/SourcePackages/checkouts"
        package = self.checkouts / "SlicerKit"
        package.mkdir(parents=True)
        (package / "third-party.json").write_text(json.dumps({"version": 1, "components": LISTS["slicerkit"]}))
        git = ["git", "-C", str(package), "-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "core.hooksPath=/dev/null"]
        subprocess.run([*git, "init", "-q"], check=True)
        subprocess.run([*git, "add", "third-party.json"], check=True)
        subprocess.run([*git, "commit", "-q", "-m", "list"], check=True)
        self.revision = subprocess.run([*git, "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout.strip()

    def write(self, revision: str) -> None:
        (self.root / "Package.resolved").write_text(json.dumps(
            {"pins": [{"identity": "slicerkit", "state": {"version": "0.6.0", "revision": revision}}], "version": 3}))
        (self.root / "third-party.json").write_text(json.dumps(
            {"version": 1, "repo": "h3ckman/forge-ios", "components": LISTS["forge-ios"],
             "includes": [{"name": "SlicerKit", "version": "0.6.0", "pin": "Package.resolved"}]}))

    def test_reads_the_checkout_at_the_pin(self) -> None:
        self.write(self.revision)
        lists, found = check_listing.load_lists(self.root)
        self.assertEqual(found, [])
        self.assertEqual(lists["slicerkit"], LISTS["slicerkit"])
        self.assertEqual(lists["forge-ios"], LISTS["forge-ios"])

    def test_a_checkout_at_another_revision_fails(self) -> None:
        self.write("0" * 40)
        lists, found = check_listing.load_lists(self.root)
        self.assertNotIn("slicerkit", lists)
        self.assertEqual(len(found), 1)
        self.assertIn("resolvePackageDependencies", found[0])


if __name__ == "__main__":
    unittest.main()
