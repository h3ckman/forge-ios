# SPDX-License-Identifier: AGPL-3.0-only
"""The token grants of the workflows that call others. Run: python3 -m unittest discover -s .github/scripts"""

import pathlib
import re
import unittest

WORKFLOWS = pathlib.Path(__file__).resolve().parent.parent / "workflows"
LEVEL = {"none": 0, "read": 1, "write": 2}


def job_blocks(text):
    """{job id: the job's lines}, for the jobs under `jobs:`."""
    jobs, current = {}, None
    body = text.split("\njobs:\n", 1)[1]
    for line in body.splitlines():
        key = re.match(r"^  ([A-Za-z0-9_-]+):\s*(#.*)?$", line)
        if key:
            current = jobs.setdefault(key.group(1), [])
        elif re.match(r"^\S", line):
            break
        elif current is not None:
            current.append(line)
    return jobs


def permissions(lines):
    """A job's `permissions:` map, in its order: [(scope, level)]."""
    grants, inside = [], False
    for line in lines:
        if re.match(r"^    permissions:\s*$", line):
            inside = True
            continue
        if inside:
            item = re.match(r"^      ([a-z-]+):\s*(read|write|none)\b", line)
            if not item:
                break
            grants.append(item.groups())
    return grants


class WeeklyCallerTests(unittest.TestCase):
    def test_the_weekly_run_grants_actions_write_first(self):
        # Kit 1.6's weekly run deletes old runs on deleted branches; a caller without the grant
        # fails to start once kit-v1 moves.
        lines = job_blocks((WORKFLOWS / "weekly.yml").read_text())["weekly"]
        self.assertEqual(permissions(lines)[0], ("actions", "write"))
        self.assertIn("actions: write   # the runs job deletes old runs on deleted branches", "\n".join(lines))


class AppleCallerTests(unittest.TestCase):
    def test_each_caller_grants_exactly_what_apple_yml_asks_for(self):
        # A called workflow's jobs get no more than the caller grants, checked for every job, so a
        # caller grants the most any apple.yml job asks for, and no more.
        most = {}
        for lines in job_blocks((WORKFLOWS / "apple.yml").read_text()).values():
            for scope, level in permissions(lines):
                if LEVEL[level] > LEVEL.get(most.get(scope, "none"), 0):
                    most[scope] = level
        callers = 0
        for path in sorted(WORKFLOWS.glob("*.yml")):
            for job, lines in job_blocks(path.read_text()).items():
                if any("uses: ./.github/workflows/apple.yml" in line for line in lines):
                    callers += 1
                    with self.subTest(caller=f"{path.name} {job}"):
                        self.assertEqual(dict(permissions(lines)), most)
        self.assertEqual(callers, 3)


if __name__ == "__main__":
    unittest.main()
