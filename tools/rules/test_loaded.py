# SPDX-License-Identifier: AGPL-3.0-only
"""Tests for loaded.py: the patterns as Claude Code reads them, and the check that every view loads
the UI and SwiftUI rulebooks and every test file the testing one.

    python3 -m unittest discover -s tools/rules
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loaded  # noqa: E402

UI = '---\npaths:\n  - "App/Sources/**/*.swift"\n---\n\n# UI\n'
SWIFTUI = '---\npaths:\n  - "{App,Gallery}/Sources/**/*.swift"\n---\n\n# SwiftUI\n'
TESTING = '---\npaths:\n  - "**/Tests/**"\n---\n\n# Testing\n'
VIEW = "import SwiftUI\n\nstruct ShelfView: View {\n    var body: some View { Text(\"Shelf\") }\n}\n"
MODEL = "import Observation\n\n@MainActor @Observable final class ShelfModel {}\n"


def books(ui: str = UI, swiftui: str = SWIFTUI, testing: str = TESTING) -> list[loaded.Rule]:
    return [loaded.Rule("ui.md", ui), loaded.Rule("swiftui.md", swiftui), loaded.Rule("testing.md", testing)]


class PatternTests(unittest.TestCase):
    def test_braces_expand_nested(self) -> None:
        self.assertEqual(loaded.expand("{a/{b,c},d}/*.swift"), ["a/b/*.swift", "a/c/*.swift", "d/*.swift"])

    def test_double_star_crosses_folders_and_single_star_does_not(self) -> None:
        rule = loaded.Rule("r.md", '---\npaths:\n  - "App/**/*.swift"\n  - "*.xctestplan"\n---\n')
        self.assertTrue(rule.matches("App/X.swift"))
        self.assertTrue(rule.matches("App/Sources/Discover/X.swift"))
        self.assertTrue(rule.matches("Forge.xctestplan"))
        self.assertFalse(rule.matches("App/Sources/X.json"))
        self.assertFalse(rule.matches("Plans/Forge.xctestplan"))

    def test_bytes_leave_out_the_frontmatter(self) -> None:
        self.assertEqual(loaded.Rule("ui.md", UI).bytes, len("\n# UI\n"))


class CheckTests(unittest.TestCase):
    def test_a_view_in_a_ui_folder_passes(self) -> None:
        self.assertEqual(loaded.coverage_problems(books(), {"App/Sources/Shelf/ShelfView.swift": VIEW}), [])

    def test_a_view_in_a_folder_no_pattern_names_fails_naming_it(self) -> None:
        problems = loaded.coverage_problems(books(), {"Packages/NewKit/Sources/NewKit/Shelf.swift": VIEW})
        self.assertEqual(len(problems), 1)
        self.assertIn("Packages/NewKit/Sources/NewKit/Shelf.swift", problems[0])
        self.assertIn("ui.md", problems[0])
        self.assertIn("swiftui.md", problems[0])

    def test_a_view_named_without_view_still_counts(self) -> None:
        source = "import SwiftUI\n\nstruct GlassCard<Content: View>: View {\n    var body: some View { EmptyView() }\n}\n"
        problems = loaded.coverage_problems(books(swiftui='---\npaths:\n  - "Gallery/**"\n---\n'),
                                            {"App/Sources/Kit/GlassCard.swift": source})
        self.assertEqual(len(problems), 1)
        self.assertIn("swiftui.md", problems[0])

    def test_styles_modifiers_and_previews_count_as_views(self) -> None:
        for source in ("struct Pill: ButtonStyle {}\n", "struct Lift: ViewModifier {}\n", "#Preview { Text(\"x\") }\n"):
            with self.subTest(source=source):
                problems = loaded.coverage_problems(books(), {"Packages/NewKit/Sources/NewKit/Thing.swift": source})
                self.assertEqual(len(problems), 1)

    def test_a_model_outside_the_ui_folders_passes(self) -> None:
        self.assertEqual(loaded.coverage_problems(books(), {"Packages/NewKit/Sources/NewKit/ShelfModel.swift": MODEL}), [])

    def test_a_test_file_must_load_the_testing_rules(self) -> None:
        files = {"Packages/NewKit/Tests/NewKitTests/ShelfTests.swift": "import Testing\n"}
        self.assertEqual(loaded.coverage_problems(books(), files), [])
        problems = loaded.coverage_problems(books(testing='---\npaths:\n  - "App/Tests/**"\n---\n'), files)
        self.assertEqual(len(problems), 1)
        self.assertIn("testing.md", problems[0])

    def test_a_view_in_a_test_file_needs_only_the_testing_rules(self) -> None:
        self.assertEqual(loaded.coverage_problems(books(), {"App/Tests/HostTests.swift": VIEW}), [])

    def test_the_repo_as_it_is_passes(self) -> None:
        self.assertEqual(loaded.coverage_problems(loaded.rules(), loaded.tracked_swift()), [])


if __name__ == "__main__":
    unittest.main()
