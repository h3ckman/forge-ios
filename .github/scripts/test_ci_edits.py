# SPDX-License-Identifier: AGPL-3.0-only
"""Tests for ci_edits.py. Run: python3 -m unittest discover -s .github/scripts"""

import pathlib
import subprocess
import sys
import unittest

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import ci_edits  # noqa: E402

ROOT = HERE.parent.parent
GUARD = "github.event.action != 'edited' || github.event.changes.base"

GOOD = f"""\
name: CI
on:
  pull_request:
    types: [opened, edited, synchronize, reopened, ready_for_review]
  push:
    branches: [main]
concurrency:
  group: ci-${{{{ github.event.action == 'edited' && !github.event.changes.base && 'edit-' || '' }}}}${{{{ github.ref }}}}
  cancel-in-progress: true
jobs:
  release-note:
    if: github.event_name == 'pull_request'
    uses: h3ckman/forge/.github/workflows/release-note.yml@kit-v1

  docs:   # the cheap checks
    if: {GUARD}   # not on a title or description edit
    runs-on: ubuntu-latest
    steps:
      - run: echo "if: not a job key"

  portable-changes:
    if: ${{{{ {GUARD} }}}}
    runs-on: ubuntu-slim

  portable:
    needs: portable-changes
    if: needs.portable-changes.outputs.portable == 'true'
    runs-on: ubuntu-latest

  tokens:
    needs: [portable-changes]
    runs-on: ubuntu-latest

  combined:
    if: ({GUARD}) && github.repository == 'h3ckman/forge-ios'
    runs-on: ubuntu-latest
"""


def errors(text):
    return ci_edits.check(text)


class CheckTests(unittest.TestCase):
    def test_a_well_formed_file_passes(self):
        self.assertEqual(errors(GOOD), [])

    def test_a_job_without_the_guard_runs_on_a_text_edit(self):
        text = GOOD.replace(f"  docs:   # the cheap checks\n    if: {GUARD}   # not on a title or description edit\n",
                            "  docs:   # the cheap checks\n")
        self.assertEqual(errors(text), ["job docs runs on a title or description edit: give it `if: " + GUARD + "`"])

    def test_a_guard_an_or_can_bypass_fails(self):
        text = GOOD.replace(f"    if: ({GUARD}) && github.repository", f"    if: always() || ({GUARD}) && github.repository")
        self.assertIn("combined", " ".join(errors(text)))

    def test_a_dependent_job_that_runs_after_a_skip_fails(self):
        text = GOOD.replace("    needs: [portable-changes]\n", "    needs: [portable-changes]\n    if: always()\n")
        self.assertIn("job tokens runs on a title or description edit", " ".join(errors(text)))

    def test_the_required_release_note_check_is_never_skipped_on_an_edit(self):
        text = GOOD.replace("    if: github.event_name == 'pull_request'\n", f"    if: {GUARD}\n", 1)
        self.assertIn("release-note", " ".join(errors(text)))

    def test_a_missing_release_note_job_fails(self):
        text = GOOD.replace("  release-note:", "  note:")
        self.assertIn("no release-note job", " ".join(errors(text)))

    def test_edited_stays_a_trigger(self):
        text = GOOD.replace("opened, edited, synchronize", "opened, synchronize")
        self.assertIn("edited", " ".join(errors(text)))

    def test_edits_have_their_own_concurrency_group(self):
        text = GOOD.replace(
            "${{ github.event.action == 'edited' && !github.event.changes.base && 'edit-' || '' }}", "")
        self.assertIn("concurrency", " ".join(errors(text)))

    def test_the_mac_required_check_is_not_a_job_here(self):
        text = GOOD + "\n  app:\n    name: App / required\n    if: " + GUARD + "\n    runs-on: ubuntu-latest\n"
        self.assertIn("App / required", " ".join(errors(text)))


class RepoTests(unittest.TestCase):
    def test_the_repos_ci_yml_passes(self):
        self.assertEqual(errors((ROOT / ".github/workflows/ci.yml").read_text()), [])

    def test_apple_yml_never_runs_on_an_edit(self):
        # App / required comes from apple.yml: an edit must neither run nor skip it.
        self.assertEqual(ci_edits.pull_request_types((ROOT / ".github/workflows/apple.yml").read_text()),
                         ["opened", "synchronize", "reopened"])

    def test_the_command_line_names_each_problem_and_fails(self):
        result = subprocess.run([sys.executable, "-I", str(HERE / "ci_edits.py"), "/nonexistent/ci.yml"],
                                capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("ci.yml", result.stderr)


if __name__ == "__main__":
    unittest.main()
