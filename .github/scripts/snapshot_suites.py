# SPDX-License-Identifier: AGPL-3.0-only
"""The snapshot suites, and which of them a pull request touches, for apple.yml's test job.

The snapshot suites are the ones Unit.xctestplan skips: the Forge plan is the Unit plan plus them.
apple.yml runs the Unit part first, then the suites a pull request touches, then the rest, so the
fast signal comes first; every suite still runs. "Touches" only orders the suites, so it's a
heuristic and may miss: a changed file touches a suite when it is the suite's own test file, one of
its reference pictures, or a file or folder named by the start of the suite's name ("Create" for
OverhaulCreateSnapshotTests, "Help" for HelpPageSnapshotTests); the Gallery's sources touch its
render suite. A path's top folder (App, Gallery) names no suite, and shared code (ForgeUI, the
tokens, the snapshot helper) touches no suite in particular.

Usage:
  snapshot_suites.py suites [--plan Unit.xctestplan]            every snapshot suite, Target/Suite
  snapshot_suites.py touched [--plan Unit.xctestplan] < files   the ones the listed files touch
Tests: python3 -m unittest discover -s .github/scripts
"""

import argparse
import json
import pathlib
import re
import sys


class PlanError(Exception):
    """The plan can't be read, or names no skipped suite."""


def suites(plan):
    """Every suite the Unit plan skips, as "Target/Suite", in the plan's order."""
    found = [
        f"{target['target']['name']}/{suite['name']}"
        for target in plan.get("testTargets", [])
        for suite in target.get("skippedTests", {}).get("suites", [])
    ]
    if not found:
        raise PlanError("the Unit plan skips no suite, so it lists no snapshot suite")
    return found


def _words(name):
    """The words in a name, lowercase, with "licence" spelled one way."""
    spaced = re.sub(r"(?<=[a-z0-9])(?=[A-Z])", " ", name)
    return [w.lower().replace("licence", "license") for w in re.split(r"[^A-Za-z0-9]+", spaced) if w]


def _stem(suite):
    """The words that name what a suite draws: OverhaulCreateSnapshotTests gives ["create"]."""
    words = _words(suite)
    while words and words[-1] in ("snapshot", "tests"):
        words.pop()
    if len(words) > 1 and words[0] == "overhaul":
        words = words[1:]
    return words


def _names(path):
    """The word lists of a path's folders below the top one (App, Gallery: too broad to name a
    suite) and of its file name without the extension."""
    parts = pathlib.PurePosixPath(path).parts
    stem = pathlib.PurePosixPath(parts[-1]).stem if parts else ""
    return [_words(p) for p in parts[1:-1]] + [_words(stem)]


def _touches(suite, path):
    name = suite.split("/", 1)[1]
    if pathlib.PurePosixPath(path).stem == name:
        return True
    stem = _stem(name)
    if not stem:
        return False
    if "/Snapshots/" in path:
        # Reference pictures are named for what they draw: overhaul-create-home-compact.png.
        picture = _words(pathlib.PurePosixPath(path).stem)
        full = _words(re.sub(r"(Snapshot)?Tests$", "", name))
        if picture[: len(full)] == full or picture[: len(stem)] == stem:
            return True
    if name == "GalleryRenderTests" and path.startswith("Gallery/Sources/"):
        # It draws every entry; the matrix (GallerySnapshotTests) is too long to move up.
        return True
    for words in _names(path):
        # A name that starts the suite's ("help" for help page) or that the suite's starts.
        n = min(len(words), len(stem))
        if n and words[:n] == stem[:n]:
            return True
    return False


def touched(all_suites, files):
    """The suites the files touch, in the plan's order, each once."""
    return [s for s in all_suites if any(_touches(s, f) for f in files)]


def _read_plan(path):
    try:
        return json.loads(pathlib.Path(path).read_text())
    except (OSError, ValueError) as error:
        raise PlanError(f"can't read {path}: {error}") from error


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("command", choices=["suites", "touched"])
    parser.add_argument("--plan", default="Unit.xctestplan")
    args = parser.parse_args(argv)
    try:
        found = suites(_read_plan(args.plan))
    except PlanError as error:
        print(f"snapshot_suites.py: {error}", file=sys.stderr)
        return 1
    if args.command == "touched":
        found = touched(found, [line.strip() for line in sys.stdin if line.strip()])
    for suite in found:
        print(suite)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
