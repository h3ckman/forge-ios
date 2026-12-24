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


def runs_on(lines):
    for line in lines:
        match = re.match(r"^    runs-on:\s*(.*?)\s*$", line)
        if match:
            return match.group(1)
    return None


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
                self.assertTrue((first_condition(jobs[job]) or "").startswith(GUARD),
                                f"{job}'s if: should start with {GUARD!r}")
        self.assertEqual(sorted(j for j in mac if j != "test"), ["size", "slicerkit", "testflight"])


if __name__ == "__main__":
    unittest.main()
