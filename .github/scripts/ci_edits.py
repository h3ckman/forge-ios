# SPDX-License-Identifier: AGPL-3.0-only
"""Checks how ci.yml treats a pull request's title or description edit (Alex, 2026-12-23).

ci.yml keeps the `edited` activity type, because the release-note check reads the title and body.
On an edit that isn't a base change, every other job is skipped: GitHub sends `changes.base` only
when the target branch changed (the pull_request `edited` payload's schema, octokit/webhooks), and
then everything runs. A skipped job reports "Success" even as a required check (GitHub Docs,
"Using conditions to control job execution"), so a required check's job must never be one of them.

It fails, naming the job, unless:
- `pull_request` keeps `edited` among its types;
- the release-note job (required as "release-note / check") exists and has no edit guard;
- no job here is named "App / required" (apple.yml's test job is that check, and doesn't run on
  `edited`);
- every other job's `if:` is exactly GUARD, or starts with `(GUARD) && `, or the job needs such a
  job and has no `always()`, `cancelled()` or `failure()` that would run it after a skip;
- the concurrency group names edits, so an edit never cancels a run testing code.

It reads the file's own layout (two-space indents, one-line `if:`), not YAML in general.

Usage: ci_edits.py [.github/workflows/ci.yml]
Tests: python3 -m unittest discover -s .github/scripts
"""

import pathlib
import re
import sys

GUARD = "github.event.action != 'edited' || github.event.changes.base"
REQUIRED = {"release-note"}
STATUS_FUNCTIONS = re.compile(r"\b(always|cancelled|failure)\(\)")


def _expression(value):
    """An `if:` value without its ${{ }} wrapper or surrounding spaces."""
    value = value.strip()
    match = re.fullmatch(r"\$\{\{(.*)\}\}", value)
    return (match.group(1) if match else value).strip()


def _jobs(text):
    """{job id: {"if": str|None, "needs": [ids], "name": str|None}}, in file order."""
    jobs, current, in_jobs = {}, None, False
    for line in text.splitlines():
        if re.match(r"^jobs:\s*(#.*)?$", line):
            in_jobs = True
            continue
        if in_jobs and re.match(r"^\S", line):
            in_jobs = False
        if not in_jobs:
            continue
        key = re.match(r"^  ([A-Za-z0-9_-]+):\s*(#.*)?$", line)
        if key:
            current = jobs.setdefault(key.group(1), {"if": None, "needs": [], "name": None})
            continue
        field = re.match(r"^    (if|needs|name):\s*(.*?)\s*$", line)
        if current is None or not field:
            continue
        name, value = field.groups()
        value = re.sub(r"\s+#.*$", "", value)  # a trailing comment; none of these values holds a #
        if name == "needs":
            current["needs"] = [n.strip() for n in value.strip("[]").split(",") if n.strip()]
        else:
            current[name] = value
    return jobs


def pull_request_types(text):
    """The activity types under `on: pull_request: types: […]`."""
    match = re.search(r"^  pull_request:\s*\n(?:    \S.*\n)*?    types:\s*\[([^\]]*)\]", text, re.MULTILINE)
    return [t.strip() for t in match.group(1).split(",")] if match else []


def _guarded(condition):
    if condition is None:
        return False
    expression = _expression(condition)
    return expression == GUARD or expression.startswith(f"({GUARD}) && ")


def check(text):
    """The problems, each a sentence naming what to fix; empty when the file is right."""
    problems = []
    if "edited" not in pull_request_types(text):
        problems.append("pull_request doesn't list `edited`: the release-note check must re-run on an edit")
    jobs = _jobs(text)
    for required in sorted(REQUIRED):
        if required not in jobs:
            problems.append(f"no {required} job: it is a required check")
        elif "edited" in (jobs[required]["if"] or ""):
            problems.append(f"job {required} is a required check, so an edit must never skip it")

    skipped = set()
    for job_id, job in jobs.items():
        if job_id in REQUIRED:
            continue
        if (job["name"] or "").strip("'\"") == "App / required":
            problems.append(f"job {job_id} is named App / required, which apple.yml's test job is")
            continue
        after_skip = job["if"] is not None and STATUS_FUNCTIONS.search(job["if"])
        if _guarded(job["if"]) or (any(n in skipped for n in job["needs"]) and not after_skip):
            skipped.add(job_id)
        else:
            problems.append(f"job {job_id} runs on a title or description edit: give it `if: {GUARD}`")

    group = re.search(r"^concurrency:\s*\n  group:\s*(.*)$", text, re.MULTILINE)
    if not group or "github.event.action == 'edited'" not in group.group(1) \
            or "github.event.changes.base" not in group.group(1):
        problems.append("the concurrency group doesn't set edits apart, so an edit can cancel a run testing code")
    return problems


def main(argv):
    path = argv[0] if argv else ".github/workflows/ci.yml"
    try:
        text = pathlib.Path(path).read_text()
    except OSError as error:
        print(f"ci_edits.py: can't read {path}: {error}", file=sys.stderr)
        return 2
    problems = check(text)
    for problem in problems:
        print(f"{path}: {problem}", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
