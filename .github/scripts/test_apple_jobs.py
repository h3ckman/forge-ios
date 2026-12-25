# SPDX-License-Identifier: AGPL-3.0-only
"""apple.yml's Mac jobs say whether they run on a pull request. Run: python3 -m unittest discover -s .github/scripts"""

import pathlib
import re
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from test_workflow_grants import WORKFLOWS, job_blocks  # noqa: E402

GUARD = "github.event_name != 'pull_request' && "


def first_condition(lines):
    """A job's `if:` without `${{`, or None: one line, or a folded `>-` block joined as YAML folds it."""
    for i, line in enumerate(lines):
        match = re.match(r"^    if:\s*(.*?)\s*$", line)
        if not match:
            continue
        value = match.group(1)
        if value in (">-", ">"):
            folded = []
            for more in lines[i + 1:]:
                if not more.startswith("      "):
                    break
                folded.append(more.strip())
            value = " ".join(folded)
        return re.sub(r"^\$\{\{\s*", "", value)
    return None


def guarded(condition):
    """Whether a job's `if:` keeps it off pull requests: the guard first, and no `||` anywhere."""
    return condition is not None and condition.startswith(GUARD) and "||" not in condition


def runs_on(lines):
    for line in lines:
        match = re.match(r"^    runs-on:\s*(.*?)\s*$", line)
        if match:
            return match.group(1)
    return None


class GuardedTests(unittest.TestCase):
    # The kit's weekly check (h3ckman/forge#403): the guard first, and no `||` anywhere, since in
    # `guard && x || y` the `y` alone could run the job on a pull request.
    def test_the_guard_first_and_no_or_is_guarded(self):
        self.assertTrue(guarded("github.event_name != 'pull_request' && inputs.size"))
        self.assertTrue(guarded("github.event_name != 'pull_request' && a && (b == 'c')"))

    def test_an_or_anywhere_is_not_guarded(self):
        self.assertFalse(guarded("github.event_name != 'pull_request' && x || y"))
        self.assertFalse(guarded("github.event_name != 'pull_request' && (x || y)"))

    def test_a_guard_that_isnt_first_is_not_guarded(self):
        self.assertFalse(guarded("inputs.size && github.event_name != 'pull_request'"))
        self.assertFalse(guarded(None))


class PullRequestGuardTests(unittest.TestCase):
    def test_every_mac_job_but_the_tests_says_it_never_runs_on_a_pull_request(self):
        # The kit's weekly report reads triggers, not conditions, so a Mac job in a workflow that a
        # pull request triggers says itself that it doesn't run on one (h3ckman/forge-ios#400).
        jobs = job_blocks((WORKFLOWS / "apple.yml").read_text())
        mac = [job for job, lines in jobs.items() if not (runs_on(lines) or "").startswith("ubuntu-")]
        self.assertIn("test", mac)
        for job in mac:
            if job == "test":
                continue
            with self.subTest(job=job):
                self.assertTrue(guarded(first_condition(jobs[job])),
                                f"{job}'s if: should start with {GUARD!r} and hold no ||")
        self.assertEqual(sorted(j for j in mac if j != "test"), ["size", "slicerkit", "testflight"])


ROOT = WORKFLOWS.parent.parent


def decide_script():
    """The `changes` job's Decide step, as the shell script it runs."""
    lines = (WORKFLOWS / "apple.yml").read_text().splitlines()
    start = next(i for i, line in enumerate(lines) if line.strip() == "- name: Decide")
    run = next(i for i in range(start, len(lines)) if lines[i].strip() == "run: |")
    indent = len(lines[run]) - len(lines[run].lstrip()) + 2
    body = []
    for line in lines[run + 1:]:
        if line.strip() and len(line) - len(line.lstrip()) < indent:
            break
        body.append(line[indent:])
    return "\n".join(body) + "\n"


class DecideTests(unittest.TestCase):
    def decide(self, **env):
        import subprocess
        import tempfile
        with tempfile.NamedTemporaryFile("r", suffix=".out") as output:
            base = {"PATH": "/usr/bin:/bin", "EVENT": "pull_request", "APP": "", "UI": "", "LOCAL_MODEL": "false",
                    "SKIP_SNAPSHOTS": "false", "PLAN": "", "SIZE": "", "SLICERKIT": "", "APP_FILES": "[]",
                    "GITHUB_OUTPUT": output.name}
            result = subprocess.run(["bash", "-eo", "pipefail", "-c", decide_script()], cwd=ROOT,
                                    env={**base, **env}, capture_output=True, text=True)
            outputs = dict(line.split("=", 1) for line in output.read().splitlines() if "=" in line)
        return result, outputs

    def test_an_empty_filter_result_fails_rather_than_skipping_the_tests(self):
        # A failed decision runs everything; an empty one must not read as "no app path changed".
        for app, ui in [("", ""), ("", "false"), ("true", ""), ("yes", "false")]:
            with self.subTest(app=app, ui=ui):
                result, _ = self.decide(APP=app, UI=ui)
                self.assertNotEqual(result.returncode, 0, result.stdout)
                self.assertIn("::error::", result.stdout + result.stderr)

    def test_no_app_path_is_nothing_to_test(self):
        result, outputs = self.decide(APP="false", UI="false")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(outputs["test"], "false")

    def test_app_paths_without_ui_run_the_unit_plan(self):
        result, outputs = self.decide(APP="true", UI="false")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((outputs["test"], outputs["plan"]), ("true", "Unit"))

    def test_ui_paths_run_the_forge_plan_with_the_touched_suites_first(self):
        result, outputs = self.decide(APP="true", UI="true", APP_FILES='["App/Sources/Create/A.swift"]')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((outputs["test"], outputs["plan"]), ("true", "Forge"))
        self.assertIn("ForgeTests/OverhaulCreateSnapshotTests", outputs["first"])


class AppPathsTests(unittest.TestCase):
    def test_the_scripts_the_test_job_runs_are_app_paths(self):
        # A change to one of them changes how the app is tested, so it must run the Mac tests.
        apple = (WORKFLOWS / "apple.yml").read_text()
        scripts = sorted(set(re.findall(r"\.github/scripts/[A-Za-z0-9_.-]+\.(?:sh|py)", apple)))
        self.assertTrue(scripts)
        for script in scripts:
            with self.subTest(script=script):
                self.assertIn(script, self.app_paths())

    def test_the_files_the_license_tests_read_are_app_paths(self):
        # third-party.json ships in the app; LicensesTests compares it and the texts with the others.
        for path in ["third-party.json", "LICENSE", "third_party/llama.cpp/VERSION", ".github/workflows/release.yml"]:
            with self.subTest(path=path):
                self.assertTrue((ROOT / path).is_file())
                self.assertIn(path, self.app_paths())

    def app_paths(self):
        text = (ROOT / ".github/app-paths.yml").read_text()
        return re.findall(r'^  - "([^"]+)"$', text.split("\napp:\n", 1)[1].split("\nlocal-model:\n", 1)[0], re.MULTILINE)


if __name__ == "__main__":
    unittest.main()
